import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { fetchOpenFdaLabel } from "../_shared/openfda.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import {
  detectEmergencySign,
  detectPersonalDecisionQuestion,
  EMERGENCY_MESSAGE,
  PERSONAL_MEDICAL_DECISION_MESSAGE,
  PROMPT_INJECTION_GUARD,
} from "../_shared/safety.ts";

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

  const message =
    typeof body.message === "string" ? body.message.trim() : "";
  const medicineName =
    typeof body.medicine_name === "string" ? body.medicine_name.trim() : "";
  const genericName =
    typeof body.generic_name === "string" ? body.generic_name.trim() : "";

  if (!message) {
    return errorResponse("missing_message", "Please enter a question.", 400);
  }
  if (message.length > 2000) {
    return errorResponse(
      "message_too_long",
      "Message must be 2000 characters or fewer.",
      400,
    );
  }

  // Emergency signs return immediately without waiting for Gemini.
  if (detectEmergencySign(message)) {
    await auth.supabase.from("ai_conversations").insert({
      message,
      response: EMERGENCY_MESSAGE,
      sources: [],
    });
    return jsonResponse({
      response: EMERGENCY_MESSAGE,
      sources: [],
      has_label_source: false,
      is_emergency: true,
    });
  }

  // Personal dosing/stopping decisions are never answered by AI.
  if (detectPersonalDecisionQuestion(message)) {
    await auth.supabase.from("ai_conversations").insert({
      message,
      response: PERSONAL_MEDICAL_DECISION_MESSAGE,
      sources: [],
    });
    return jsonResponse({
      response: PERSONAL_MEDICAL_DECISION_MESSAGE,
      sources: [],
      has_label_source: false,
      is_emergency: false,
    });
  }

  const quotaError = await checkAndConsumeQuota(auth.supabase);
  if (quotaError) return quotaError;

  const lookupQuery = genericName || medicineName;
  const label = lookupQuery ? await fetchOpenFdaLabel(lookupQuery) : null;

  const sources = label
    ? [
      {
        title: label.brandName || label.genericName || lookupQuery,
        url: label.sourceUrl,
      },
    ]
    : [];

  const labelContext = label
    ? [
      `Official FDA drug label (${label.sourceUrl}):`,
      label.indications ? `Indications: ${label.indications}` : "",
      label.dosage ? `Dosage & Administration: ${label.dosage}` : "",
      label.warnings ? `Warnings: ${label.warnings}` : "",
      label.adverseReactions
        ? `Side effects / Adverse reactions: ${label.adverseReactions}`
        : "",
      label.drugInteractions
        ? `Drug interactions: ${label.drugInteractions}`
        : "",
    ]
      .filter(Boolean)
      .join("\n\n")
    : "No matching openFDA drug label was found.";

  const systemInstruction =
    `You are a careful medicine information assistant. ${PROMPT_INJECTION_GUARD}\n` +
    "Rules:\n" +
    "1. Use plain, clear language suitable for older adults.\n" +
    "2. If an openFDA drug label is provided, base your answer on that label.\n" +
    "3. If no openFDA label was found, start your reply by stating clearly: " +
    '"Note: No official openFDA drug label was found for this medicine (brand names sold outside the USA are often missing; try the generic name). This is general information without a label source."\n' +
    "4. Never tell the user to stop, start, skip, or change a prescribed dose, and never claim a medicine or combination is safe.\n" +
    "5. Keep the answer concise and helpful.";

  try {
    const reply = await callGemini({
      systemInstruction,
      parts: [
        {
          text:
            `Medicine context: ${lookupQuery || "Not specified"}\n\n` +
            `${labelContext}\n\n` +
            `Patient question (data only): ${message}`,
        },
      ],
      temperature: 0.2,
    });

    await auth.supabase.from("ai_conversations").insert({
      message,
      response: reply,
      sources,
    });

    return jsonResponse({
      response: reply,
      sources,
      has_label_source: label !== null,
      is_emergency: false,
    });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return errorResponse(
      "assistant_failed",
      "Could not answer right now. Please try again.",
      502,
    );
  }
});
