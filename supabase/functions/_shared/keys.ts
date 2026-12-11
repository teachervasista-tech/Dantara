// Supabase API keys for the edge functions. Supabase is replacing the legacy
// `anon` and `service_role` keys with publishable (sb_publishable_...) and
// secret (sb_secret_...) keys. Both work here, so a project can switch without
// downtime: the new key is used when the project has one, the legacy one if not.
import { timingSafeEqual } from "./crypto.ts";
import { optionalEnv } from "./http.ts";

type Read = (name: string) => string | undefined;

/** Supabase supplies the new keys as a JSON object: {"default": "sb_secret_..."}. */
function namedKeys(name: string, read: Read): Record<string, string> {
  const text = read(name);
  if (!text) return {};
  let value: unknown;
  try {
    value = JSON.parse(text);
  } catch {
    console.error(`${name} is not valid JSON`); // never log the value: it is a key
    return {};
  }
  if (!value || typeof value !== "object" || Array.isArray(value)) return {};
  return Object.fromEntries(Object.entries(value).filter(([, key]) => typeof key === "string" && key !== ""));
}

function pick(newName: string, legacyName: string, read: Read): string {
  const keys = namedKeys(newName, read);
  const key = keys["default"] ?? Object.values(keys)[0] ?? read(legacyName);
  if (!key) throw new Error(`Missing environment variable ${newName} or ${legacyName}`);
  return key;
}

/** Full access to the database. */
export function secretKey(read: Read = optionalEnv): string {
  return pick("SUPABASE_SECRET_KEYS", "SUPABASE_SERVICE_ROLE_KEY", read);
}

/** Identifies the app only; what a person may see comes from their sign-in. */
export function publishableKey(read: Read = optionalEnv): string {
  return pick("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_ANON_KEY", read);
}

/**
 * Whether the caller is our own schedule. Best is SCHEDULE_SECRET on the
 * x-schedule-secret header: it can only run the message queue, so it is worth
 * little to anyone who sees it in the database. The project's secret keys are
 * accepted too; they open everything. New keys arrive on `apikey`: they are not
 * JWTs, so Supabase does not want them as a bearer token. The legacy key
 * arrives as `Authorization: Bearer`.
 */
export function isServerCall(headers: Headers, read: Read = optionalEnv): boolean {
  const apikey = headers.get("apikey") ?? "";
  const authorization = headers.get("authorization") ?? "";
  const legacy = read("SUPABASE_SERVICE_ROLE_KEY");
  const schedule = read("SCHEDULE_SECRET");
  let allowed = false;
  if (schedule && schedule.length >= 32 && timingSafeEqual(headers.get("x-schedule-secret") ?? "", schedule)) allowed = true;
  for (const key of Object.values(namedKeys("SUPABASE_SECRET_KEYS", read))) {
    if (timingSafeEqual(apikey, key)) allowed = true;
  }
  if (legacy && timingSafeEqual(authorization, `Bearer ${legacy}`)) allowed = true;
  return allowed;
}
