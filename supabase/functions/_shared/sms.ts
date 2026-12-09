// SMS through MSG91's template API (Flow, v5). Indian rules (TRAI DLT) allow
// business SMS only from approved templates, so we send the MSG91 template id
// and its variables by name: a template written as "Hi ##name##" gets
// { name: "Asha" }. Our {{name}} placeholders map one to one.
import { templateVariables } from "./templates.ts";
import { toWhatsAppNumber } from "./whatsapp.ts";

export const MSG91_FLOW_URL = "https://control.msg91.com/api/v5/flow";

/** DLT rejects long values; links and names are well under this. */
const MAX_VAR_LENGTH = 100;

/** The request body for one SMS. Only the variables the SMS wording uses are sent. */
export function smsRequest(opts: {
  templateId: string;
  to: string;
  body: string;
  vars: Record<string, string>;
}): Record<string, unknown> {
  const recipient: Record<string, string> = { mobiles: toWhatsAppNumber(opts.to) };
  for (const name of templateVariables(opts.body)) {
    const value = opts.vars[name];
    if (value === undefined) throw new Error(`Missing SMS value: ${name}`);
    recipient[name] = value.replace(/\s+/g, " ").trim().slice(0, MAX_VAR_LENGTH);
  }
  // short_url off: links stay ours, not a third-party redirect.
  return { template_id: opts.templateId, short_url: "0", recipients: [recipient] };
}

/** MSG91 answers {"type":"success","message":"<request id>"} or {"type":"error","message":"..."}. */
export function parseSmsResponse(status: number, body: any): { id: string } {
  if (status < 400 && body?.type === "success") return { id: String(body.message ?? "") };
  throw new Error(`SMS not sent: ${typeof body?.message === "string" ? body.message : `HTTP ${status}`}`);
}

export async function sendSms(payload: Record<string, unknown>, authKey: string): Promise<{ id: string }> {
  const res = await fetch(MSG91_FLOW_URL, {
    method: "POST",
    headers: { "content-type": "application/json", accept: "application/json", authkey: authKey },
    body: JSON.stringify(payload),
  });
  return parseSmsResponse(res.status, await res.json().catch(() => ({})));
}
