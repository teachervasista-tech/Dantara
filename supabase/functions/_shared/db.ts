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

/**
 * The row a query must return. Throws when the query failed or found nothing,
 * so callers never read fields of null (the function's error handler takes over).
 */
export function must<R extends { data: unknown; error: unknown }>(result: R, what: string): NonNullable<R["data"]> {
  if (result.error) throw result.error;
  if (result.data === null || result.data === undefined) throw new Error(`${what} not found`);
  return result.data as NonNullable<R["data"]>;
}
