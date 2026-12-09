// Creating patient links. The raw token goes only into the message; the
// database keeps its SHA-256.
import { randomToken, sha256Hex } from "./crypto.ts";
import type { Purpose } from "./link_view.ts";

/** How long each kind of link stays open. */
export const linkDays: Record<Purpose, number> = { appointment: 30, plan: 30, payment: 15, documents: 30 };

export async function newLinkToken(): Promise<{ token: string; sha256: string }> {
  const token = randomToken();
  return { token, sha256: await sha256Hex(token) };
}

export function linkUrl(baseUrl: string, token: string): string {
  return `${baseUrl.replace(/\/+$/, "")}/p/${token}`;
}

export function linkExpiry(purpose: Purpose, now: Date): Date {
  return new Date(now.getTime() + linkDays[purpose] * 86_400_000);
}

/** Tokens are URL-safe base64 of 24 random bytes (32 characters). */
export function looksLikeToken(s: unknown): s is string {
  return typeof s === "string" && /^[A-Za-z0-9_-]{32,64}$/.test(s);
}
