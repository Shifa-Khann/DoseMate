import { requireAuth } from "../_shared/auth.ts";
import { corsHeaders, errorResponse, jsonResponse } from "../_shared/cors.ts";
import { callGemini, GeminiError } from "../_shared/gemini.ts";
import { fetchOpenFdaLabel } from "../_shared/openfda.ts";
import { checkAndConsumeQuota } from "../_shared/quota.ts";
import { PROMPT_INJECTION_GUARD } from "../_shared/safety.ts";

const NO_INTERACTION_FOUND_MESSAGE =
  "No information found. This does not mean the combination is safe. Ask a pharmacist or doctor.";

const DATABASE_LIMITATION_NOTE =
  "This check searches official openFDA drug labels only and is not a complete interaction database.";

interface MedicineInput {
  name: string;
  generic_name?: string;
}

async function resolveRxNavIngredients(query: string): Promise<string[]> {
  const clean = query.trim();
  if (!clean) return [];
  const terms = new Set<string>([clean.toLowerCase()]);

  try {
    const rxcuiRes = await fetch(
      `https://rxnav.nlm.nih.gov/REST/rxcui.json?name=${encodeURIComponent(clean)}&search=1`,
      { signal: AbortSignal.timeout(5_000) },
    );
    if (!rxcuiRes.ok) return Array.from(terms);
    const rxcuiJson = await rxcuiRes.json();
    const ids: string[] = Array.isArray(rxcuiJson?.idGroup?.rxnormId)
      ? rxcuiJson.idGroup.rxnormId.map((id: unknown) => String(id))
      : [];
    if (ids.length === 0) return Array.from(terms);

    const relRes = await fetch(
      `https://rxnav.nlm.nih.gov/REST/rxcui/${encodeURIComponent(ids[0])}/related.json?tty=IN`,
      { signal: AbortSignal.timeout(5_000) },
    );
    if (!relRes.ok) return Array.from(terms);
    const relJson = await relRes.json();
    const groups = relJson?.relatedGroup?.conceptGroup;
    if (Array.isArray(groups)) {
      for (const group of groups) {
        const props = group?.conceptProperties;
        if (!Array.isArray(props)) continue;
        for (const p of props) {
          if (typeof p?.name === "string" && p.name.trim()) {
            terms.add(p.name.trim().toLowerCase());
          }
        }
      }
    }
  } catch {
    // RxNav normalization is best-effort; fallback to provided names.
  }

  return Array.from(terms);
}

function extractExcerpt(text: string, term: string): string {
  const lower = text.toLowerCase();
  const idx = lower.indexOf(term.toLowerCase());
  if (idx < 0) return "";
  const start = Math.max(0, idx - 180);
  const end = Math.min(text.length, idx + term.length + 320);
  const prefix = start > 0 ? "..." : "";
  const suffix = end < text.length ? "..." : "";
  return `${prefix}${text.slice(start, end).trim()}${suffix}`;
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

  const rawMeds = Array.isArray(body.medicines) ? body.medicines : [];
  const medicines: MedicineInput[] = rawMeds
    .filter((m): m is Record<string, unknown> => Boolean(m && typeof m === "object"))
    .map((m) => ({
      name: typeof m.name === "string" ? m.name.trim() : "",
      generic_name:
        typeof m.generic_name === "string" ? m.generic_name.trim() : undefined,
    }))
    .filter((m) => m.name.length > 0)
    .slice(0, 10);

  if (medicines.length < 2) {
    return errorResponse(
      "need_two_medicines",
      "Select at least 2 medicines to check interactions.",
      400,
    );
  }

  const quotaError = await checkAndConsumeQuota(auth.supabase);
  if (quotaError) return quotaError;

  const resolved = await Promise.all(
    medicines.map(async (med) => {
      const lookup = med.generic_name || med.name;
      const [ingredients, label] = await Promise.all([
        resolveRxNavIngredients(lookup),
        fetchOpenFdaLabel(lookup),
      ]);
      const searchTerms = Array.from(
        new Set([
          med.name.toLowerCase(),
          ...(med.generic_name ? [med.generic_name.toLowerCase()] : []),
          ...ingredients,
        ]),
      ).filter((t) => t.length >= 3);

      return { med, label, searchTerms };
    }),
  );

  const matches: Array<{
    source_medicine: string;
    target_medicine: string;
    excerpt: string;
    source_url: string;
  }> = [];

  for (let i = 0; i < resolved.length; i++) {
    const a = resolved[i];
    const interactionText = a.label?.drugInteractions ?? "";
    if (!interactionText) continue;

    for (let j = 0; j < resolved.length; j++) {
      if (i === j) continue;
      const b = resolved[j];
      for (const term of b.searchTerms) {
        const excerpt = extractExcerpt(interactionText, term);
        if (excerpt) {
          matches.push({
            source_medicine: a.med.name,
            target_medicine: b.med.name,
            excerpt,
            source_url: a.label!.sourceUrl,
          });
          break;
        }
      }
    }
  }

  if (matches.length === 0) {
    return jsonResponse({
      found: false,
      message: NO_INTERACTION_FOUND_MESSAGE,
      database_note: DATABASE_LIMITATION_NOTE,
      matches: [],
      explanation: null,
    });
  }

  const systemInstruction =
    `You explain official drug label interaction excerpts in plain language for a patient. ${PROMPT_INJECTION_GUARD}\n` +
    "Rules:\n" +
    "1. Base your explanation ONLY on the provided label excerpts.\n" +
    "2. Never say a medicine or combination is safe.\n" +
    "3. Keep it concise and advise asking a doctor or pharmacist.";

  const excerptsText = matches
    .map(
      (m, idx) =>
        `Match ${idx + 1} (${m.source_medicine} label mentioning ${m.target_medicine}):\n${m.excerpt}`,
    )
    .join("\n\n");

  try {
    const explanation = await callGemini({
      systemInstruction,
      parts: [{ text: excerptsText }],
      temperature: 0.2,
    });

    return jsonResponse({
      found: true,
      message: "Potential label mentions found.",
      database_note: DATABASE_LIMITATION_NOTE,
      matches,
      explanation,
    });
  } catch (err) {
    if (err instanceof GeminiError) {
      return errorResponse(err.code, err.message, err.status);
    }
    return jsonResponse({
      found: true,
      message: "Potential label mentions found.",
      database_note: DATABASE_LIMITATION_NOTE,
      matches,
      explanation: null,
    });
  }
});
