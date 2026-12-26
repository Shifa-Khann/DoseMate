import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import { PROMPT_INJECTION_GUARD } from "../_shared/safety.ts";

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    needs_medical_judgement: { type: "BOOLEAN" },
    message: { type: "STRING" },
    suggestions: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          time: { type: "STRING", description: "24-hour HH:mm format" },
          reason: { type: "STRING" },
        },
        required: ["time", "reason"],
      },
    },
  },
  required: ["needs_medical_judgement", "message", "suggestions"],
};

const TIME_PATTERN = /^([01]\d|2[0-3]):([0-5]\d)$/;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return errorResponse("method_not_allowed", "Method not allowed.", 405);
  }

  const auth = await requireAuth(req);
  if (auth instanceof Response) return auth;

  let body: Record<string, unknown>;
  try {
    body = (await req.json()) as Record<string, unknown>;
  } catch {
    return errorResponse("invalid_json", "Invalid request body.", 400);
  }

  const routine =
    typeof body.daily_routine === "string" ? body.daily_routine.trim() : "";
  const frequency =
    typeof body.frequency === "string" ? body.frequency.trim() : "daily";
  const instructions =
    typeof body.instructions === "string" ? body.instructions.trim() : "";
  const expectedCount =
    typeof body.dose_count === "number" && Number.isFinite(body.dose_count)
      ? Math.round(body.dose_count)
      : 0;

  if (!routine) {
    return errorResponse(
      "missing_routine",
      "Please describe your daily routine.",
      400,
    );
  }
  if (routine.length > 1000) {
    return errorResponse(
      "routine_too_long",
      "Routine description must be 1000 characters or fewer.",
      400,
    );
  }
  if (expectedCount < 1 || expectedCount > 12) {
    return errorResponse(
      "invalid_dose_count",
      "Add at least 1 reminder time before asking for schedule suggestions.",
      400,
    );
  }

  const quotaError = await checkAndConsumeQuota(auth.supabase);
  if (quotaError) return quotaError;

  const systemInstruction =
    `You suggest practical reminder times of day for a patient's medicine. ${PROMPT_INJECTION_GUARD}\n` +
    "Rules:\n" +
    `1. You MUST suggest EXACTLY ${expectedCount} distinct times in 24-hour HH:mm format.\n` +
    "2. Never change the number of doses, frequency, or instructions.\n" +
    "3. Respect the medicine instructions (for example 'after food', 'at bedtime', 'before breakfast').\n" +
    "4. If the instructions require clinical judgement (for example tapering, sliding-scale insulin, symptom-based timing, or conflicting medical rules), set needs_medical_judgement = true, return an empty suggestions array, and explain clearly that a doctor or pharmacist should advise.";

  const prompt = JSON.stringify({
    daily_routine: routine,
    frequency,
    dose_count: expectedCount,
    instructions: instructions || null,
  });

  try {
    const rawText = await callGemini({
      systemInstruction,
      parts: [{ text: `Suggest reminder times for:\n${prompt}` }],
      responseSchema: RESPONSE_SCHEMA,
      temperature: 0.2,
    });

    const parsed = JSON.parse(rawText) as {
      needs_medical_judgement?: unknown;
      message?: unknown;
      suggestions?: unknown[];
    };

    const needsJudgement = parsed.needs_medical_judgement === true;
    const message =
      typeof parsed.message === "string" && parsed.message.trim()
        ? parsed.message.trim()
        : "Suggested times based on your routine.";

    if (needsJudgement) {
      return jsonResponse({
        needs_medical_judgement: true,
        message,
        suggestions: [],
      });
    }

    const rawSuggestions = Array.isArray(parsed.suggestions)
      ? parsed.suggestions
      : [];

    const validSuggestions: Array<{ time: string; reason: string }> = [];
    const seenTimes = new Set<string>();
    for (const item of rawSuggestions) {
      if (!item || typeof item !== "object") continue;
      const rec = item as Record<string, unknown>;
      const time = typeof rec.time === "string" ? rec.time.trim() : "";
      const reason = typeof rec.reason === "string" ? rec.reason.trim() : "";
      if (!TIME_PATTERN.test(time) || seenTimes.has(time)) continue;
      seenTimes.add(time);
      validSuggestions.push({
        time,
        reason: reason || "Fits your daily routine.",
      });
    }

    // Code-enforced guard: reject any suggestion that changes the dose count.
    if (validSuggestions.length !== expectedCount) {
      return errorResponse(
        "dose_count_mismatch",
        "Could not generate a schedule matching your prescribed dose count.",
        502,
      );
    }

    validSuggestions.sort((a, b) => a.time.localeCompare(b.time));

    return jsonResponse({
      needs_medical_judgement: false,
      message,
      suggestions: validSuggestions,
    });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return errorResponse(
      "schedule_failed",
      "Could not suggest a schedule right now.",
      502,
    );
  }
});
