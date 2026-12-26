export interface GeminiPart {
  text?: string;
  inline_data?: {
    mime_type: string;
    data: string;
  };
}

export interface GeminiCallOptions {
  systemInstruction: string;
  parts: GeminiPart[];
  responseSchema?: Record<string, unknown>;
  temperature?: number;
  timeoutMs?: number;
}

export class GeminiError extends Error {
  constructor(
    public readonly code: string,
    message: string,
    public readonly status = 502,
  ) {
    super(message);
  }
}

export async function callGemini(options: GeminiCallOptions): Promise<string> {
  const apiKey = Deno.env.get("GEMINI_API_KEY");
  if (!apiKey) {
    throw new GeminiError(
      "ai_not_configured",
      "AI service is not configured.",
      500,
    );
  }

  const model = Deno.env.get("GEMINI_MODEL") || "gemini-3.8-flash";
  const endpoint =
    `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  const generationConfig: Record<string, unknown> = {
    temperature: options.temperature ?? 0.2,
  };
  if (options.responseSchema) {
    generationConfig.response_mime_type = "application/json";
    generationConfig.response_schema = options.responseSchema;
  }

  const payload = {
    system_instruction: {
      parts: [{ text: options.systemInstruction }],
    },
    contents: [
      {
        role: "user",
        parts: options.parts,
      },
    ],
    generationConfig,
  };

  let response: Response;
  try {
    response = await fetch(endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey,
      },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(options.timeoutMs ?? 25_000),
    });
  } catch (err) {
    if (err instanceof DOMException && err.name === "TimeoutError") {
      throw new GeminiError(
        "ai_timeout",
        "The AI service took too long to respond. Please try again.",
        504,
      );
    }
    throw new GeminiError(
      "ai_unreachable",
      "Could not reach the AI service right now.",
      502,
    );
  }

  if (!response.ok) {
    throw new GeminiError(
      "ai_upstream_error",
      "The AI service could not process this request.",
      502,
    );
  }

  const data = await response.json();
  const text = data?.candidates?.[0]?.content?.parts?.[0]?.text;
  if (typeof text !== "string" || text.trim().length === 0) {
    throw new GeminiError(
      "ai_empty_response",
      "The AI service returned an empty response.",
      502,
    );
  }
  return text.trim();
}
