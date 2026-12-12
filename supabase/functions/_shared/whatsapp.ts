// WhatsApp Cloud API (Meta). Approved templates use positional parameters
// {{1}}, {{2}}...; our template bodies name them, in the same order of first use.
import { NoAccountError } from "./accounts.ts";
import { hmacSha256Hex, timingSafeEqual } from "./crypto.ts";
import { templateVariables } from "./templates.ts";

/** A refusal from the WhatsApp Cloud API, with Meta's error code. */
export class WhatsAppError extends Error {
  readonly code?: number;
  constructor(message: string, code?: number) {
    super(message);
    this.code = code;
  }
}

/**
 * Errors that will not go away on retry, so the message fails at once (and
 * falls back to SMS): the number cannot get WhatsApp messages (131026), or is
 * not on a test number's allowed list (131030). Also numbers we cannot dial, and
 * a clinic that has not added the account.
 */
export function isPermanentFailure(e: unknown): boolean {
  if (e instanceof WhatsAppError) return e.code === 131026 || e.code === 131030;
  if (e instanceof NoAccountError) return true;
  return e instanceof Error && e.message.startsWith("Not an Indian mobile number");
}

/** 91XXXXXXXXXX for a 10-digit Indian mobile. */
export function toWhatsAppNumber(phone: string): string {
  const digits = phone.replace(/\D/g, "");
  const local = digits.slice(-10);
  if (!/^[6-9]\d{9}$/.test(local)) throw new Error(`Not an Indian mobile number: ${phone}`);
  return `91${local}`;
}

/** Meta's code for a patient's language; English for any we have no templates in. */
export function whatsAppLanguage(language: string): string {
  return language === "hi" || language === "te" ? language : "en";
}

export function templateMessage(opts: {
  to: string;
  templateName: string;
  language: string;
  body: string;
  vars: Record<string, string>;
}): Record<string, unknown> {
  const params = templateVariables(opts.body).map((name) => {
    const value = opts.vars[name];
    if (value === undefined) throw new Error(`Missing template value: ${name}`);
    // WhatsApp rejects parameters with newlines, tabs or 4+ spaces.
    return { type: "text", text: value.replace(/[\n\t]+/g, " ").replace(/ {4,}/g, "   ") };
  });
  return {
    messaging_product: "whatsapp",
    to: toWhatsAppNumber(opts.to),
    type: "template",
    template: {
      name: opts.templateName,
      language: { code: whatsAppLanguage(opts.language) },
      components: params.length ? [{ type: "body", parameters: params }] : [],
    },
  };
}

/** Meta signs webhook bodies with the app secret: X-Hub-Signature-256: sha256=<hex>. */
export async function verifyMetaSignature(rawBody: string, header: string | null, appSecret: string): Promise<boolean> {
  if (!header?.startsWith("sha256=")) return false;
  return timingSafeEqual(await hmacSha256Hex(appSecret, rawBody), header.slice(7));
}

export interface InboundUpdate {
  statuses: { providerId: string; status: string; error?: string }[];
  messages: { from: string; text: string }[];
}

/**
 * Delivery statuses and replies. With [phoneNumberId], only those for that
 * number: one Meta app may serve several clinics' numbers, and a reply to one
 * clinic must never act on another clinic's patients.
 */
export function parseInbound(payload: any, phoneNumberId?: string): InboundUpdate {
  const out: InboundUpdate = { statuses: [], messages: [] };
  for (const entry of payload?.entry ?? []) {
    for (const change of entry?.changes ?? []) {
      const value = change?.value ?? {};
      if (phoneNumberId !== undefined && String(value.metadata?.phone_number_id ?? "") !== phoneNumberId) continue;
      for (const s of value.statuses ?? []) {
        out.statuses.push({ providerId: s.id, status: s.status, error: s.errors?.[0]?.title });
      }
      for (const m of value.messages ?? []) {
        const text = m.text?.body ?? m.button?.text ?? m.interactive?.button_reply?.title ?? "";
        out.messages.push({ from: m.from, text });
      }
    }
  }
  return out;
}

const stopWords = new Set(["stop", "unsubscribe", "stop all", "रुको", "बंद"]);
export function isStop(text: string): boolean {
  return stopWords.has(text.trim().toLowerCase());
}

/** "1" or "yes" in reply to a confirmation or reminder. */
export function isConfirm(text: string): boolean {
  return ["1", "yes", "confirm", "हाँ", "हां"].includes(text.trim().toLowerCase());
}

/** Our status names for Meta's delivery statuses. */
export function statusFor(meta: string): "sent" | "delivered" | "read" | "failed" | null {
  return ({ sent: "sent", delivered: "delivered", read: "read", failed: "failed" } as const)[meta as "sent"] ?? null;
}
