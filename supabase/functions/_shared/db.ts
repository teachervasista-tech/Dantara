// Supabase clients for edge functions (Deno only).
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { env } from "./http.ts";

/** Bypasses RLS: use only after checking who is asking. */
export function serviceClient(): SupabaseClient {
  return createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/** Acts as the signed-in staff member, so RLS applies. */
export function userClient(req: Request): SupabaseClient {
  return createClient(env("SUPABASE_URL"), env("SUPABASE_ANON_KEY"), {
    global: { headers: { authorization: req.headers.get("authorization") ?? "" } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
}
