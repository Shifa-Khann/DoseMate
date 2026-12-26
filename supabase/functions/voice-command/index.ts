import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import { PROMPT_INJECTION_GUARD } from "../_shared/safety.ts";

const ALLOWED_INTENTS = new Set([
  "list_today",
  "dose_status",
  "list_upcoming",
  "mark_taken",
  "open_prescription_upload",
  "unknown",
]);

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    intent: {
      type: "STRING",
      enum: [
        "list_today",
        "dose_status",
        "list_upcoming",
        "mark_taken",
        "open_prescription_upload",
        "unknown",
      ],
    },
    medicine_query: { type: "STRING", nullable: true },
  },
  required: ["intent"],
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

  const transcript =
    typeof body.transcript === "string" ? body.transcript.trim() : "";
  if (!transcript) {
    return errorResponse("missing_transcript", "No speech text received.", 400);
  }
  if (transcript.length > 500) {
    return errorResponse(
      "transcript_too_long",
      "Voice command must be 500 characters or fewer.",
      400,
    );
  }

  const quotaError = await checkAndConsumeQuota(auth.supabase);
  if (quotaError) return quotaError;

  const systemInstruction =
    `Classify a patient's short voice transcript into exactly one allowed app intent. ${PROMPT_INJECTION_GUARD}\n` +
    "Allowed intents:\n" +
    "- list_today: user asks what medicines/doses they have today.\n" +
    "- dose_status: user asks whether they took a medicine or how many doses are left.\n" +
    "- list_upcoming: user asks what is next or upcoming.\n" +
    "- mark_taken: user says they took a medicine or wants to mark a dose as taken.\n" +
    "- open_prescription_upload: user wants to add/upload/scan a prescription.\n" +
    "- unknown: anything else.\n" +
    "If a specific medicine name is mentioned, put it in medicine_query; otherwise null.";

  try {
    const rawText = await callGemini({
      systemInstruction,
      parts: [{ text: `Transcript: ${transcript}` }],
      responseSchema: RESPONSE_SCHEMA,
      temperature: 0.0,
    });

    const parsed = JSON.parse(rawText) as {
      intent?: unknown;
      medicine_query?: unknown;
    };

    const rawIntent = typeof parsed.intent === "string" ? parsed.intent : "";
    const intent = ALLOWED_INTENTS.has(rawIntent) ? rawIntent : "unknown";
    const medicineQuery =
      typeof parsed.medicine_query === "string" && parsed.medicine_query.trim()
        ? parsed.medicine_query.trim().slice(0, 120)
        : null;

    return jsonResponse({
      intent,
      medicine_query: medicineQuery,
    });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return errorResponse(
      "voice_failed",
      "Could not understand that voice command.",
      502,
    );
  }
});
