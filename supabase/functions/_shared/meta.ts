// Sending through the WhatsApp Cloud API (Deno).
import { env } from "./http.ts";
import { WhatsAppError, whatsAppLanguage } from "./whatsapp.ts";

const GRAPH = "https://graph.facebook.com/v21.0";

export async function sendWhatsApp(payload: Record<string, unknown>): Promise<{ id: string }> {
  const res = await fetch(`${GRAPH}/${env("WHATSAPP_PHONE_NUMBER_ID")}/messages`, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Bearer ${env("WHATSAPP_TOKEN")}` },
    body: JSON.stringify(payload),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new WhatsAppError(json?.error?.message ?? `WhatsApp HTTP ${res.status}`, json?.error?.code);
  return { id: json.messages?.[0]?.id ?? "" };
}

/**
 * Languages the one-time code template is approved in, from
 * WHATSAPP_OTP_LANGUAGES. WhatsApp refuses a language it has not approved, which
 * would lock the patient out, so add "te" only after approval.
 */
export function otpLanguage(language: string, approved = (globalThis as any).Deno?.env.get("WHATSAPP_OTP_LANGUAGES") ?? "en,hi"): string {
  const code = whatsAppLanguage(language);
  return approved.split(",").map((l: string) => l.trim()).includes(code) ? code : "en";
}

/** Authentication template with a one-time code (body {{1}} and copy-code button). */
export function otpMessage(to: string, code: string, language: string): Record<string, unknown> {
  const name = (globalThis as any).Deno?.env.get("WHATSAPP_OTP_TEMPLATE") ?? "dantara_otp";
  return {
    messaging_product: "whatsapp",
    to,
    type: "template",
    template: {
      name,
      language: { code: otpLanguage(language) },
      components: [
        { type: "body", parameters: [{ type: "text", text: code }] },
        { type: "button", sub_type: "url", index: "0", parameters: [{ type: "text", text: code }] },
      ],
    },
  };
}
