// Mirrors packages/core/lib/src/messaging/messages.dart.

const variable = /\{\{\s*([a-z_]+)\s*\}\}/g;

export function templateVariables(body: string): string[] {
  return [...new Set([...body.matchAll(variable)].map((m) => m[1]))];
}

export interface TemplateRow {
  language: string;
  active: boolean;
  sms_template_id?: string | null;
  sms_body?: string | null;
}

/**
 * The version of a message to send: the patient's language when it is switched
 * on (and, for SMS, registered), otherwise English. Undefined when English is
 * off too. An SMS falls back to an English row without a template id, so the
 * caller can say what is missing.
 */
export function pickTemplate<T extends TemplateRow>(rows: T[], language: string, sms: boolean): T | undefined {
  const on = rows.filter((t) => t.active);
  const ready = (t: T) => !sms || Boolean(t.sms_template_id && t.sms_body);
  return on.find((t) => t.language === language && ready(t)) ?? on.find((t) => t.language === "en");
}

export function renderTemplate(body: string, vars: Record<string, string>): string {
  const missing = templateVariables(body).filter((v) => !(v in vars));
  if (missing.length) throw new Error(`Missing template values: ${missing.join(", ")}`);
  return body.replace(variable, (_, name: string) => vars[name]);
}
