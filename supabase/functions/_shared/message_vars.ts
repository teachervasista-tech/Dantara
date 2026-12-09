// Values for template placeholders, gathered by whatsapp-send.
import { firstName, formatInr, formatIst } from "./format.ts";

export interface MessageContext {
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
    vars.datetime = formatIst(c.appointment.starts_at);
    if (c.appointment.dentist) vars.dentist = c.appointment.dentist.replace(/^Dr\.?\s*/i, "");
    if (c.appointment.procedure) vars.procedure = c.appointment.procedure;
  }
  if (c.dentist) vars.dentist = c.dentist.replace(/^Dr\.?\s*/i, "");
  if (c.procedure) vars.procedure = c.procedure;
  if (c.amountPaise !== undefined) vars.amount = formatInr(c.amountPaise);
  if (c.link) vars.link = c.link;
  if (c.reason) vars.reason = c.reason;
  return { ...vars, ...(c.extra ?? {}) };
}

/** Which link a message carries, by template. */
export function linkPurposeFor(templateKey: string): "appointment" | "plan" | "payment" | "documents" | null {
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
