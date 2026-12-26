import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import { PROMPT_INJECTION_GUARD } from "../_shared/safety.ts";

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    summary: { type: "STRING" },
  },
  required: ["summary"],
};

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

  const taken = typeof body.taken === "number" ? body.taken : 0;
  const skipped = typeof body.skipped === "number" ? body.skipped : 0;
  const missed = typeof body.missed === "number" ? body.missed : 0;
  const adherencePercent =
    typeof body.adherence_percent === "number" ? body.adherence_percent : null;
  const previousPercent =
    typeof body.previous_adherence_percent === "number"
      ? body.previous_adherence_percent
      : null;
  const medicines = Array.isArray(body.medicines)
    ? body.medicines.filter((m): m is string => typeof m === "string").slice(0, 30)
    : [];

  const quotaError = await checkAndConsumeQuota(auth.supabase);
  if (quotaError) return quotaError;

  const systemInstruction =
    `You write a brief, encouraging weekly medicine adherence summary for a patient. ${PROMPT_INJECTION_GUARD}\n` +
    "Rules:\n" +
    "1. Use ONLY the exact numbers provided by the app. Never calculate or invent numbers.\n" +
    "2. Compare this week with last week gently when previous_adherence_percent is provided.\n" +
    "3. Avoid blame or guilt if doses were missed.\n" +
    "4. Suggest discussing any ongoing difficulties with their doctor or pharmacist.";

  const prompt = JSON.stringify({
    taken,
    skipped,
    missed,
    adherence_percent: adherencePercent,
    previous_adherence_percent: previousPercent,
    medicines,
  });

  try {
    const rawText = await callGemini({
      systemInstruction,
      parts: [
        {
          text:
            "Write a short 3-4 sentence weekly adherence summary from these pre-calculated stats:\n" +
            prompt,
        },
      ],
      responseSchema: RESPONSE_SCHEMA,
      temperature: 0.3,
    });

    const parsed = JSON.parse(rawText) as { summary?: unknown };
    if (typeof parsed.summary !== "string" || !parsed.summary.trim()) {
      return errorResponse(
        "invalid_ai_output",
        "Could not generate weekly summary.",
        502,
      );
    }

    return jsonResponse({ summary: parsed.summary.trim() });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return errorResponse(
      "summary_failed",
      "Could not generate weekly summary right now.",
      502,
    );
  }
});
