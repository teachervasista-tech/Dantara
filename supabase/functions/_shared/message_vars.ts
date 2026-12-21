// Values for template placeholders, gathered by whatsapp-send.
import { firstName, formatInr, formatIst } from "./format.ts";
import { templateVariables } from "./templates.ts";

/** A treatment's name and after-care in other languages, as stored on procedures. */
export type Translations = Record<string, { name?: string; aftercare?: string; checked?: boolean }> | null | undefined;

/** The checked translation in [language], or null: patients never see a draft. */
export function checkedTranslation(t: Translations, language: string): { name: string; aftercare: string } | null {
  const v = t?.[language];
  return v?.checked ? { name: v.name?.trim() ?? "", aftercare: v.aftercare?.trim() ?? "" } : null;
}

export interface MessageContext {
  /** Language of the template being filled in. */
  language?: string;
  /** Treatment names in that language, by English name. */
  names?: Record<string, string>;
  patientName: string;
  clinicName: string;
  clinicPhone: string;
  appointment?: { starts_at: string; dentist?: string | null; procedure?: string | null };
  dentist?: string | null;
  amountPaise?: number;
  link?: string;
  reason?: string;
  procedure?: string | null;
  /** Values queued with the message (they win over computed ones). */
  extra?: Record<string, string>;
}

export function messageVars(c: MessageContext): Record<string, string> {
  const vars: Record<string, string> = {
    name: firstName(c.patientName),
    clinic: c.clinicName,
    phone: c.clinicPhone,
  };
  if (c.appointment) {
    vars.datetime = formatIst(c.appointment.starts_at, c.language);
    if (c.appointment.dentist) vars.dentist = c.appointment.dentist.replace(/^Dr\.?\s*/i, "");
    if (c.appointment.procedure) vars.procedure = c.appointment.procedure;
  }
  if (c.dentist) vars.dentist = c.dentist.replace(/^Dr\.?\s*/i, "");
  if (c.procedure) vars.procedure = c.procedure;
  if (c.amountPaise !== undefined) vars.amount = formatInr(c.amountPaise);
  if (c.link) vars.link = c.link;
  if (c.reason) vars.reason = c.reason;
  const all = { ...vars, ...(c.extra ?? {}) };
  for (const key of ["procedure", "reason"]) {
    if (all[key] && c.names?.[all[key]]) all[key] = c.names[all[key]];
  }
  return all;
}

/**
 * Which link a message carries, by template. Null when its wording has no
 * {{link}}: such a message needs no patient website.
 */
export function linkPurposeFor(
  templateKey: string,
  wording: string,
): "appointment" | "plan" | "payment" | "documents" | null {
  if (!templateVariables(wording).includes("link")) return null;
  switch (templateKey) {
    case "appointment_confirmation":
    case "appointment_reminder":
      return "appointment";
    case "plan_share":
      return "plan";
    case "payment_link":
    case "receipt": // the bills page, with what was paid
      return "payment";
    case "post_op":
      return "documents";
    default:
      return null;
  }
}
