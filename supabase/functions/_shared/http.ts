// Small HTTP helpers shared by the edge functions.

export const corsHeaders: Record<string, string> = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type",
  "access-control-allow-methods": "GET, POST, OPTIONS",
};

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "content-type": "application/json; charset=utf-8" },
  });
}

/** A message the patient or staff member can read; details stay in the logs. */
export function fail(message: string, status = 400): Response {
  return json({ error: message }, status);
}

export function preflight(req: Request): Response | null {
  return req.method === "OPTIONS" ? new Response("ok", { headers: corsHeaders }) : null;
}

/** Postgres error codes raised by our functions, mapped to HTTP. */
export function statusForDbError(code: string | undefined): number {
  if (code === "42501") return 403;
  if (code === "22000" || code === "23505" || code === "23514") return 409;
  return 500;
}

/** Messages our SQL raises on purpose are safe to show; anything else is not. */
export function dbErrorMessage(err: { code?: string; message?: string }): string {
  return statusForDbError(err.code) === 500 ? "Something went wrong. Please try again." : (err.message ?? "Not allowed");
}

/** An optional setting: undefined when unset or empty. */
export function optionalEnv(name: string): string | undefined {
  return (globalThis as any).Deno?.env.get(name) || undefined;
}

export function env(name: string): string {
  const value = (globalThis as any).Deno?.env.get(name);
  if (!value) throw new Error(`Missing environment variable ${name}`);
  return value;
}
