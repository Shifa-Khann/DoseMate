import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import { PROMPT_INJECTION_GUARD } from "../_shared/safety.ts";

const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const ALLOWED_MIME_TYPES = new Set(["image/jpeg", "image/png", "image/webp"]);
const ALLOWED_FORMS = new Set([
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
    readable: { type: "BOOLEAN" },
    is_loose_pills: { type: "BOOLEAN" },
    refusal_reason: { type: "STRING", nullable: true },
    name: { type: "STRING", nullable: true },
    brand: { type: "STRING", nullable: true },
    strength: { type: "STRING", nullable: true },
    form: {
      type: "STRING",
      enum: ["tablet", "capsule", "syrup", "injection", "drops", "cream"],
      nullable: true,
    },
  },
  required: ["readable", "is_loose_pills"],
};

function clean(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed.slice(0, 160) : null;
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
    return errorResponse("missing_image", "Medicine package photo is required.", 400);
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
    `You read printed text from a medicine box, bottle, or blister strip. ${PROMPT_INJECTION_GUARD}\n` +
    "Strict safety rules:\n" +
    "1. NEVER identify loose pills or capsules from their color, shape, or imprint.\n" +
    "2. If the photo shows loose pills without readable printed packaging, set is_loose_pills = true, readable = false, all medicine fields to null, and refusal_reason to 'Loose pills cannot be identified from appearance. Please ask a pharmacist.'\n" +
    "3. If no printed medicine text is clearly readable, set readable = false, all medicine fields to null, and explain in refusal_reason.\n" +
    "4. Never guess unreadable fields; leave them null.";

  try {
    const rawText = await callGemini({
      systemInstruction,
      parts: [
        {
          text: "Read the printed medicine packaging text from this image into the required JSON schema.",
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

    const parsed = JSON.parse(rawText) as Record<string, unknown>;
    const isLoosePills = parsed.is_loose_pills === true;
    const readable = parsed.readable === true && !isLoosePills;
    const name = readable ? clean(parsed.name) : null;
    const brand = readable ? clean(parsed.brand) : null;
    const strength = readable ? clean(parsed.strength) : null;
    const rawForm = readable ? clean(parsed.form)?.toLowerCase() ?? null : null;
    const form = rawForm && ALLOWED_FORMS.has(rawForm) ? rawForm : null;

    if (isLoosePills || !readable || (!name && !brand)) {
      return jsonResponse({
        readable: false,
        is_loose_pills: isLoosePills,
        refusal_reason:
          clean(parsed.refusal_reason) ??
          (isLoosePills
            ? "Loose pills cannot be identified from appearance. Please ask a pharmacist."
            : "No readable text found on the package. Please ask a pharmacist or enter the details manually."),
        name: null,
        brand: null,
        strength: null,
        form: null,
      });
    }

    return jsonResponse({
      readable: true,
      is_loose_pills: false,
      refusal_reason: null,
      name,
      brand,
      strength,
      form,
    });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return errorResponse(
      "recognition_failed",
      "Could not read the medicine package.",
      502,
    );
  }
});
