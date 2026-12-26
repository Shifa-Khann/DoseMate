import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import { PROMPT_INJECTION_GUARD } from "../_shared/safety.ts";

const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const ALLOWED_MIME_TYPES = new Set(["image/jpeg", "image/png", "image/webp"]);
const ALLOWED_MEDICINE_TYPES = new Set([
  "tablet",
  "capsule",
  "syrup",
  "injection",
  "drops",
  "cream",
]);

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    items: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          name: { type: "STRING", nullable: true },
          dosage: { type: "STRING", nullable: true },
          type: {
            type: "STRING",
            enum: ["tablet", "capsule", "syrup", "injection", "drops", "cream"],
            nullable: true,
          },
          frequency_text: { type: "STRING", nullable: true },
          times_per_day: { type: "INTEGER", nullable: true },
          duration_days: { type: "INTEGER", nullable: true },
          instructions: { type: "STRING", nullable: true },
          unclear_fields: {
            type: "ARRAY",
            items: { type: "STRING" },
          },
        },
        required: ["unclear_fields"],
      },
    },
  },
  required: ["items"],
};

function sanitizeString(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed.slice(0, 200) : null;
}

function sanitizePositiveInt(value: unknown, max: number): number | null {
  if (typeof value !== "number" || !Number.isFinite(value)) return null;
  const rounded = Math.round(value);
  return rounded >= 1 && rounded <= max ? rounded : null;
}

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

  const imageBase64 =
    typeof body.image_base64 === "string" ? body.image_base64.trim() : "";
  const mimeType =
    typeof body.mime_type === "string"
      ? body.mime_type.trim().toLowerCase()
      : "image/jpeg";

  if (!imageBase64) {
    return errorResponse("missing_image", "Prescription image is required.", 400);
  }
  if (!ALLOWED_MIME_TYPES.has(mimeType)) {
    return errorResponse(
      "invalid_mime_type",
      "Unsupported image format. Use JPEG, PNG, or WebP.",
      400,
    );
  }
  const approxBytes = Math.ceil((imageBase64.length * 3) / 4);
  if (approxBytes > MAX_IMAGE_BYTES) {
    return errorResponse(
      "image_too_large",
      "Image exceeds the 5 MB size limit.",
      413,
    );
  }

  const quotaError = await checkAndConsumeQuota(auth.supabase);
  if (quotaError) return quotaError;

  const systemInstruction =
    `You extract medicine entries from prescription images for patient review. ${PROMPT_INJECTION_GUARD} ` +
    "Rules: Never guess or invent a medicine name, dosage, or frequency. " +
    "If any field is illegible, missing, or uncertain, set it to null and add its field name to unclear_fields " +
    "(possible field names: name, dosage, type, frequency_text, times_per_day, duration_days, instructions).";

  try {
    const rawText = await callGemini({
      systemInstruction,
      parts: [
        {
          text: "Extract all prescribed medicines from this prescription image into the required JSON schema.",
        },
        {
          inline_data: {
            mime_type: mimeType,
            data: imageBase64,
          },
        },
      ],
      responseSchema: RESPONSE_SCHEMA,
      temperature: 0.1,
    });

    const parsed = JSON.parse(rawText) as { items?: unknown[] };
    if (!Array.isArray(parsed.items)) {
      return errorResponse(
        "invalid_ai_output",
        "Could not read structured medicines from the prescription.",
        502,
      );
    }

    const sanitized = parsed.items
      .filter((item): item is Record<string, unknown> =>
        Boolean(item && typeof item === "object")
      )
      .slice(0, 20)
      .map((item) => {
        const name = sanitizeString(item.name);
        const dosage = sanitizeString(item.dosage);
        const rawType = sanitizeString(item.type)?.toLowerCase() ?? null;
        const type =
          rawType && ALLOWED_MEDICINE_TYPES.has(rawType) ? rawType : null;
        const frequencyText = sanitizeString(item.frequency_text);
        const timesPerDay = sanitizePositiveInt(item.times_per_day, 12);
        const durationDays = sanitizePositiveInt(item.duration_days, 365);
        const instructions = sanitizeString(item.instructions);

        const unclear = new Set<string>(
          Array.isArray(item.unclear_fields)
            ? item.unclear_fields.filter((f): f is string =>
              typeof f === "string"
            )
            : [],
        );
        if (name === null) unclear.add("name");
        if (dosage === null) unclear.add("dosage");
        if (frequencyText === null && timesPerDay === null) {
          unclear.add("frequency_text");
        }

        return {
          name,
          dosage,
          type,
          frequency_text: frequencyText,
          times_per_day: timesPerDay,
          duration_days: durationDays,
          instructions,
          unclear_fields: Array.from(unclear),
        };
      });

    return jsonResponse({ items: sanitized });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return errorResponse(
      "scan_failed",
      "Could not process this prescription image.",
      502,
    );
  }
});
