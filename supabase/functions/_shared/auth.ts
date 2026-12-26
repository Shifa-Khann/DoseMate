import {
  createClient,
  type SupabaseClient,
  type User,
} from "jsr:@supabase/supabase-js@2";
import { errorResponse } from "./cors.ts";

function resolvePublishableKey(): string {
  const keysJson = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (keysJson) {
    try {
      const parsed = JSON.parse(keysJson) as Record<string, unknown>;
      if (typeof parsed.default === "string" && parsed.default.length > 0) {
        return parsed.default;
      }
    } catch {
      // Fall back to SUPABASE_ANON_KEY below.
    }
  }
  return Deno.env.get("SUPABASE_ANON_KEY") ?? "";
}

export interface AuthContext {
  supabase: SupabaseClient;
  user: User;
}

export async function requireAuth(
  req: Request,
): Promise<AuthContext | Response> {
  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return errorResponse("unauthorized", "Missing bearer token.", 401);
  }
  const token = authHeader.slice("Bearer ".length).trim();
  if (!token) {
    return errorResponse("unauthorized", "Empty bearer token.", 401);
  }

  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const key = resolvePublishableKey();
  if (!url || !key) {
    return errorResponse(
      "server_misconfigured",
      "Supabase environment is not configured.",
      500,
    );
  }

  const supabase = createClient(url, key, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data?.user) {
    return errorResponse("unauthorized", "Invalid or expired session.", 401);
  }

  return { supabase, user: data.user };
}
