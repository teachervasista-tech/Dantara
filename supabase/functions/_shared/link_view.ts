// The page behind /p/<token>, as JSON for apps/patient_web. Parsed by
// PatientLinkView.fromJson in packages/core; fixtures/plan_link_view.json is
// checked by both test suites.
import { consentText } from "./consent.ts";
import { firstName, maskPhone } from "./format.ts";

export type Purpose = "appointment" | "plan" | "payment" | "documents";

export interface LinkRows {
  purpose: Purpose;
  clinic: { name: string; phone: string | null };
  patient: { full_name: string; phone: string };
  otpVerified: boolean;
  appointment?: {
    id: string;
    starts_at: string;
    ends_at: string;
    status: string;
    dentist: string | null;
    procedure: string | null;
    reschedule_requested_at: string | null;
  };
  plan?: { current_version: number; status: string; snapshot: unknown };
  invoices?: { number: string; invoice_date: string; total_paise: number; outstanding_paise: number }[];
}

/** Which purposes show clinical or financial details only after a one-time code. */
export function needsOtp(purpose: Purpose): boolean {
  return purpose === "plan" || purpose === "documents";
}

export function buildLinkView(r: LinkRows): Record<string, unknown> {
  const base: Record<string, unknown> = {
    purpose: r.purpose,
    clinic: { name: r.clinic.name, phone: r.clinic.phone ?? "" },
    patient_first_name: firstName(r.patient.full_name),
  };
  if (needsOtp(r.purpose) && !r.otpVerified) {
    return { ...base, otp_required: true, otp_phone: maskPhone(r.patient.phone) };
  }
  if (r.appointment) {
    const a = r.appointment;
    base.appointment = {
      id: a.id,
      starts_at: a.starts_at,
      ends_at: a.ends_at,
      status: a.status,
      dentist: a.dentist,
      procedure: a.procedure,
      reschedule_requested: a.reschedule_requested_at !== null,
    };
  }
  if (r.plan) {
    base.plan = {
      version: r.plan.current_version,
      status: r.plan.status,
      snapshot: r.plan.snapshot,
      consent: { version: "v1", text: consentText("treatment_plan", "v1") },
    };
  }
  if (r.invoices) {
    const due = r.invoices.reduce((sum, i) => sum + Math.max(0, i.outstanding_paise), 0);
    base.payment = {
      amount_due_paise: due,
      invoices: r.invoices.map((i) => ({
        number: i.number,
        date: i.invoice_date,
        total_paise: i.total_paise,
        outstanding_paise: i.outstanding_paise,
      })),
    };
  }
  return base;
}
