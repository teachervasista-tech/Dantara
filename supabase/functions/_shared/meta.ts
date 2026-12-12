// Sending through the WhatsApp Cloud API (Deno).
import type { WhatsAppAccount } from "./accounts.ts";
import { WhatsAppError, whatsAppLanguage } from "./whatsapp.ts";

const GRAPH = "https://graph.facebook.com/v21.0";

/** Sends from the clinic's own number. */
export async function sendWhatsApp(account: WhatsAppAccount, payload: Record<string, unknown>): Promise<{ id: string }> {
  const res = await fetch(`${GRAPH}/${encodeURIComponent(account.phoneNumberId)}/messages`, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Bearer ${account.token}` },
    body: JSON.stringify(payload),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new WhatsAppError(json?.error?.message ?? `WhatsApp HTTP ${res.status}`, json?.error?.code);
  return { id: json.messages?.[0]?.id ?? "" };
}

/**
 * The language of the one-time code: the patient's, if the clinic has ticked it
 * as approved for its code template. WhatsApp refuses a language it has not
 * approved, which would lock the patient out, so anything else gets English.
 */
export function otpLanguage(language: string, approved: string[] = ["en"]): string {
  const code = whatsAppLanguage(language);
  return approved.includes(code) ? code : "en";
}

/** Authentication template with a one-time code (body {{1}} and copy-code button). */
export function otpMessage(
  to: string,
  code: string,
  language: string,
  account: Pick<WhatsAppAccount, "otpTemplate" | "otpLanguages">,
): Record<string, unknown> {
  return {
    messaging_product: "whatsapp",
    to,
    type: "template",
    template: {
      name: account.otpTemplate,
      language: { code: otpLanguage(language, account.otpLanguages) },
      components: [
        { type: "body", parameters: [{ type: "text", text: code }] },
        { type: "button", sub_type: "url", index: "0", parameters: [{ type: "text", text: code }] },
      ],
    },
  };
}
