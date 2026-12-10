// The page behind /p/<token>, as JSON for apps/patient_web. Parsed by
// PatientLinkView.fromJson in packages/core; the fixtures/*_link_view.json files
// are checked by both test suites.
import { consentText, consentTranslations } from "./consent.ts";
import { firstName, maskPhone } from "./format.ts";
import { checkedTranslation, type Translations } from "./message_vars.ts";

export type Purpose = "appointment" | "plan" | "payment" | "documents";

export interface LinkRows {
  purpose: Purpose;
  clinic: { name: string; phone: string | null };
  patient: { full_name: string; phone: string; preferred_language?: string | null };
  /** The clinic's treatments that have translations; only checked ones are shown. */
  procedures?: { name: string; translations: Translations }[];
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
  documents?: DocumentRows;
}

/** A branch as stored: address is a JSON object of lines. */
export interface BranchRow {
  name: string;
  phone: string | null;
  address: Record<string, unknown> | null;
  gstin: string | null;
  state_code: string;
  organizations: { name: string } | null;
}

/** Rows behind the documents page, as the edge function selects them. */
export interface DocumentRows {
  branch: BranchRow;
  patient: {
    id: string;
    patient_code: string;
    full_name: string;
    gender: string | null;
    date_of_birth: string | null;
    medical_alerts: { kind: string; description: string; active: boolean }[];
  };
  aftercare: { starts_at: string; procedures: { name: string; aftercare: string | null; translations?: Translations } | null }[];
  prescriptions: {
    id: string;
    created_at: string;
    notes: string | null;
    staff_members: { display_name: string; registration_number: string | null } | null;
    prescription_items: { drug: string; dose: string | null; frequency: string | null; duration: string | null; instructions: string | null }[];
  }[];
  invoices: {
    id: string;
    number: string;
    invoice_date: string;
    supply_type: string;
    place_of_supply: string;
    customer_gstin: string | null;
    branches: BranchRow;
    invoice_lines: {
      description: string;
      sac_hsn: string;
      quantity: number;
      unit_price_paise: number;
      discount_paise: number;
      gst_rate_bps: number;
      taxable_paise: number;
      cgst_paise: number;
      sgst_paise: number;
      igst_paise: number;
    }[];
  }[];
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
    language: r.patient.preferred_language ?? "en",
  };
  if (needsOtp(r.purpose) && !r.otpVerified) {
    return { ...base, otp_required: true, otp_phone: maskPhone(r.patient.phone) };
  }
  const names = translatedNames(r);
  if (Object.keys(names).length) base.names = names;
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
    const translations = consentTranslations("treatment_plan", "v1");
    base.plan = {
      version: r.plan.current_version,
      status: r.plan.status,
      snapshot: r.plan.snapshot,
      consent: {
        version: "v1",
        text: consentText("treatment_plan", "v1"),
        ...(Object.keys(translations).length ? { translations } : {}),
      },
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
  if (r.documents) base.documents = documentsView(r.documents);
  return base;
}

/**
 * Checked names of the treatments on this page: language, then English name.
 * Only names the page shows are sent, so it never lists the clinic's catalogue.
 */
function translatedNames(r: LinkRows): Record<string, Record<string, string>> {
  const plan = r.plan?.snapshot as { plan?: { items?: { description?: string }[] } } | undefined;
  const shown = new Set([
    r.appointment?.procedure,
    ...(plan?.plan?.items ?? []).map((i) => i.description),
    ...(r.documents?.aftercare ?? []).map((a) => a.procedures?.name),
  ]);
  const out: Record<string, Record<string, string>> = {};
  for (const p of r.procedures ?? []) {
    if (!shown.has(p.name)) continue;
    for (const language of Object.keys(p.translations ?? {})) {
      const name = checkedTranslation(p.translations, language)?.name;
      if (name) (out[language] ??= {})[p.name] = name;
    }
  }
  return out;
}

/** Address lines joined, as printed under the clinic name. */
export function addressLine(address: Record<string, unknown> | null): string {
  return Object.values(address ?? {}).filter((v): v is string => typeof v === "string" && v.trim() !== "").join(", ");
}

function seller(b: BranchRow) {
  return {
    name: b.organizations?.name ?? b.name,
    branch: b.name,
    address: addressLine(b.address),
    phone: b.phone ?? "",
    gstin: b.gstin,
    state_code: b.state_code,
  };
}

/** Calendar day of a timestamp in India, where every clinic is. */
function istDay(iso: string): string {
  return new Date(new Date(iso).getTime() + 330 * 60_000).toISOString().slice(0, 10);
}

function documentsView(d: DocumentRows): Record<string, unknown> {
  const seen = new Set<string>();
  const aftercare: { procedure: string; date: string; text: string; translations?: Record<string, string> }[] = [];
  for (const a of d.aftercare) {
    const text = a.procedures?.aftercare?.trim();
    if (!a.procedures || !text) continue;
    const key = `${istDay(a.starts_at)} ${a.procedures.name}`;
    if (seen.has(key)) continue;
    seen.add(key);
    const translations: Record<string, string> = {};
    for (const language of Object.keys(a.procedures.translations ?? {})) {
      const t = checkedTranslation(a.procedures.translations, language)?.aftercare;
      if (t) translations[language] = t;
    }
    aftercare.push({
      procedure: a.procedures.name, date: istDay(a.starts_at), text,
      ...(Object.keys(translations).length ? { translations } : {}),
    });
  }
  return {
    clinic: seller(d.branch),
    patient: {
      id: d.patient.id,
      code: d.patient.patient_code,
      full_name: d.patient.full_name,
      gender: d.patient.gender,
      date_of_birth: d.patient.date_of_birth,
      allergies: d.patient.medical_alerts.filter((a) => a.active && a.kind === "allergy").map((a) => a.description),
    },
    aftercare,
    prescriptions: d.prescriptions.filter((p) => p.prescription_items.length > 0).map((p) => ({
      id: p.id,
      date: p.created_at,
      prescriber: p.staff_members?.display_name ?? null,
      registration: p.staff_members?.registration_number ?? null,
      notes: p.notes ?? "",
      items: p.prescription_items.map((i) => ({
        drug: i.drug,
        dose: i.dose ?? "",
        frequency: i.frequency ?? "",
        duration: i.duration ?? "",
        instructions: i.instructions ?? "",
      })),
    })),
    invoices: d.invoices.map((i) => ({
      id: i.id,
      number: i.number,
      date: i.invoice_date,
      supply: i.supply_type,
      place_of_supply: i.place_of_supply,
      customer_gstin: i.customer_gstin,
      seller: seller(i.branches),
      lines: i.invoice_lines.map((l) => ({
        description: l.description,
        sac_hsn: l.sac_hsn,
        quantity: l.quantity,
        unit_price_paise: l.unit_price_paise,
        discount_paise: l.discount_paise,
        gst_rate_bps: l.gst_rate_bps,
        taxable_paise: l.taxable_paise,
        cgst_paise: l.cgst_paise,
        sgst_paise: l.sgst_paise,
        igst_paise: l.igst_paise,
      })),
    })),
  };
}
