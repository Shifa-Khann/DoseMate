export interface OpenFdaLabel {
  brandName: string | null;
  genericName: string | null;
  setId: string | null;
  sourceUrl: string;
  indications: string;
  dosage: string;
  warnings: string;
  adverseReactions: string;
  drugInteractions: string;
}

function firstText(value: unknown, maxLen = 1800): string {
  if (!Array.isArray(value) || value.length === 0) return "";
  const joined = value.filter((v) => typeof v === "string").join("\n");
  return joined.slice(0, maxLen).trim();
}

export async function fetchOpenFdaLabel(
  medicineQuery: string,
): Promise<OpenFdaLabel | null> {
  const clean = medicineQuery.replace(/["\\]/g, " ").trim();
  if (!clean) return null;

  const searchQueries = [
    `openfda.generic_name:"${clean}"`,
    `openfda.brand_name:"${clean}"`,
  ];

  for (const q of searchQueries) {
    const url =
      `https://api.fda.gov/drug/label.json?search=${encodeURIComponent(q)}&limit=1`;
    try {
      const res = await fetch(url, { signal: AbortSignal.timeout(8_000) });
      if (!res.ok) continue;
      const json = await res.json();
      const hit = json?.results?.[0];
      if (!hit) continue;

      const openfda = hit.openfda ?? {};
      const setId = Array.isArray(openfda.spl_set_id)
        ? String(openfda.spl_set_id[0])
        : null;
      const brandName = Array.isArray(openfda.brand_name)
        ? String(openfda.brand_name[0])
        : null;
      const genericName = Array.isArray(openfda.generic_name)
        ? String(openfda.generic_name[0])
        : null;

      const sourceUrl = setId
        ? `https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=${encodeURIComponent(setId)}`
        : `https://api.fda.gov/drug/label.json?search=${encodeURIComponent(q)}&limit=1`;

      return {
        brandName,
        genericName,
        setId,
        sourceUrl,
        indications: firstText(hit.indications_and_usage),
        dosage: firstText(hit.dosage_and_administration),
        warnings: firstText(hit.warnings_and_cautions ?? hit.warnings),
        adverseReactions: firstText(hit.adverse_reactions),
        drugInteractions: firstText(hit.drug_interactions, 3000),
      };
    } catch {
      // Try next query or return null.
    }
  }

  return null;
}
