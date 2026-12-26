import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { errorResponse } from "./cors.ts";

export async function checkAndConsumeQuota(
  supabase: SupabaseClient,
): Promise<Response | null> {
  const { data, error } = await supabase.rpc("consume_ai_quota");
  if (error) {
    return errorResponse(
      "quota_error",
      "Unable to verify AI usage quota.",
      500,
    );
  }
  if (data !== true) {
    return errorResponse("rate_limited", "Daily AI limit reached", 429);
  }
  return null;
}
