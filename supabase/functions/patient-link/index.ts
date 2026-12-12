// The API behind /p/<token> (apps/patient_web). Public: the token is the key,
// and plans and documents also need a one-time code sent to the patient's phone.
// A right code gives that browser its own key (`unlock_key`), good for 24 hours;
// it sends it back as `unlock`. Anyone else holding the link needs a new code.
//
// POST { token, unlock?, action, ...args } where action is one of
//   view | send_otp | verify_otp {code} | confirm | cancel | reschedule
//   | decide_plan {version, selection, accepted, signed_name, consent_version?}
//   | pay {invoice?}
// Every successful action answers with the page (PatientLinkView JSON) or {url} for pay.
import { findAccount, NoAccountError } from "../_shared/accounts.ts";
import { linkForInvoice, outstanding, type InvoiceRow } from "../_shared/billing.ts";
import { consentSha256, shownConsentVersion } from "../_shared/consent.ts";
import { randomOtp, randomToken, sha256Hex } from "../_shared/crypto.ts";
import { serviceClient, must } from "../_shared/db.ts";
import { dbErrorMessage, fail, json, preflight, statusForDbError } from "../_shared/http.ts";
import { buildLinkView, needsOtp, type BranchRow, type DocumentRows, type LinkRows, type Purpose } from "../_shared/link_view.ts";
import { looksLikeToken } from "../_shared/links.ts";
import { otpMessage, sendWhatsApp } from "../_shared/meta.ts";
import { sendSms, smsRequest } from "../_shared/sms.ts";
import { codeMessages, type CodeResult, type CodeStart, codeStartMessages, otpHash } from "../_shared/otp.ts";
import { toWhatsAppNumber } from "../_shared/whatsapp.ts";

type Db = ReturnType<typeof serviceClient>;
const expired = () => fail("This link has expired. Please ask the clinic to send a new one.", 410);

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  if (req.method !== "POST") return fail("POST only", 405);

  let body: any;
  try {
    body = await req.json();
  } catch {
    return fail("Send JSON");
  }
  if (!looksLikeToken(body?.token)) return expired();

  const db = serviceClient();
  const tokenSha = await sha256Hex(body.token);
  const { data: t } = await db.from("patient_access_tokens").select("*").eq("token_sha256", tokenSha).maybeSingle();
  const now = new Date();
  if (!t || t.revoked_at || new Date(t.expires_at) < now) return expired();

  try {
    switch (body.action) {
      case "view":
        return json(await view(db, t, await isUnlocked(db, t, body.unlock)));

      case "send_otp": {
        if (!needsOtp(t.purpose)) return fail("No code is needed for this link");
        const p = must(await db.from("patients").select("phone, preferred_language").eq("id", t.patient_id).single(), "Patient");
        const code = randomOtp();
        const { data, error } = await db.rpc("start_link_code", {
          p_token_sha256: tokenSha, p_code_sha256: await otpHash(tokenSha, code),
        });
        if (error) throw error;
        const started = data as CodeStart;
        if (started !== "ok") return fail(codeStartMessages[started], 429);
        // From the clinic's own accounts. The patient asked for the code, so it
        // may go by SMS when WhatsApp cannot take it.
        const [whatsapp, sms] = await Promise.all([findAccount(db, t.org_id, "whatsapp"), findAccount(db, t.org_id, "sms")]);
        const smsReady = sms?.otpTemplateId ? sms : null;
        if (!whatsapp && !smsReady) throw new NoAccountError("whatsapp");
        if (whatsapp) {
          try {
            await sendWhatsApp(whatsapp, otpMessage(toWhatsAppNumber(p.phone), code, p.preferred_language, whatsapp));
            return json({ sent: true, channel: "whatsapp" });
          } catch (e) {
            if (!smsReady) throw e;
            console.warn("patient-link otp: WhatsApp failed, sending SMS", (e as Error).message);
          }
        }
        await sendSms(
          smsRequest({ templateId: smsReady!.otpTemplateId!, to: p.phone, body: "{{otp}}", vars: { otp: code } }),
          smsReady!.authKey,
        );
        return json({ sent: true, channel: "sms" });
      }

      case "verify_otp": {
        const key = randomToken();
        const { data, error } = await db.rpc("check_link_code", {
          p_token_sha256: tokenSha, p_code_sha256: await otpHash(tokenSha, String(body.code ?? "")),
          p_unlock_sha256: await sha256Hex(key),
        });
        if (error) throw error;
        const result = data as CodeResult;
        if (result !== "ok") return fail(codeMessages[result], result === "limit" ? 429 : 422);
        return json({ ...await view(db, t, true), unlock_key: key });
      }

      case "confirm":
      case "cancel":
      case "reschedule": {
        const { error } = await db.rpc("appointment_action_via_link", { p_token_sha256: tokenSha, p_action: body.action });
        if (error) return fail(dbErrorMessage(error), statusForDbError(error.code));
        return json(await view(db, t, false));
      }

      case "decide_plan": {
        // 401 sends the page back to the code; the database checks the key again.
        if (!await isUnlocked(db, t, body.unlock)) return fail("Please enter a new code to continue.", 401);
        const accepted: string[] = Array.isArray(body.accepted) ? body.accepted : [];
        // Pages opened before languages were added do not say: they showed English.
        const consentVersion = shownConsentVersion("treatment_plan", "v1", body.consent_version);
        if (accepted.length && !consentVersion) return fail("The plan has changed since it was shown; present it again", 409);
        const { error } = await db.rpc("decide_plan_via_link", {
          p_token_sha256: tokenSha,
          p_unlock_sha256: await sha256Hex(body.unlock),
          p_version: body.version,
          p_selection: body.selection ?? {},
          p_accepted: accepted,
          p_signed_name: body.signed_name ?? null,
          p_consent_version: accepted.length ? consentVersion : null,
          p_consent_sha256: accepted.length ? await consentSha256("treatment_plan", consentVersion!) : null,
          p_ip: req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() || null,
          p_user_agent: req.headers.get("user-agent")?.slice(0, 300) ?? null,
        });
        if (error) return fail(dbErrorMessage(error), statusForDbError(error.code));
        return json(await view(db, t, true));
      }

      case "pay": {
        if (t.purpose !== "payment") return fail("This link is not for payments");
        const invoices = await openInvoices(db, t.patient_id);
        const target = invoices.find((i) => (body.invoice ? i.number === body.invoice : i.outstanding_paise > 0));
        if (!target || target.outstanding_paise < 100) return fail("Nothing is due", 409);
        try {
          const link = await linkForInvoice(db, target, target.outstanding_paise, now);
          return json({ url: link.url, amount_paise: link.amountPaise });
        } catch (e) {
          if (e instanceof NoAccountError) return fail("Online payment is not available. Please pay at the clinic.", 409);
          throw e;
        }
      }

      default:
        return fail("Unknown action");
    }
  } catch (e) {
    console.error("patient-link", body.action, e);
    return fail("Something went wrong. Please try again, or call the clinic.", 500);
  }
});

async function openInvoices(db: Db, patientId: string): Promise<(InvoiceRow & { outstanding_paise: number })[]> {
  const { data, error } = await db.from("invoices")
    .select("id, org_id, branch_id, patient_id, number, invoice_date, total_paise, status")
    .eq("patient_id", patientId).eq("status", "issued").order("invoice_date", { ascending: false }).limit(20);
  if (error) throw error;
  const due = await outstanding(db, data ?? []);
  return (data ?? []).map((i) => ({ ...i, outstanding_paise: due.get(i.id)! }));
}

/** Whether this browser entered the code for this link in the last 24 hours. */
async function isUnlocked(db: Db, t: any, key: unknown): Promise<boolean> {
  if (!looksLikeToken(key)) return false;
  const { data, error } = await db.rpc("link_unlocked", { p_token_sha256: t.token_sha256, p_unlock_sha256: await sha256Hex(key) });
  if (error) throw error;
  return data === true;
}

async function view(db: Db, t: any, codeEntered: boolean): Promise<Record<string, unknown>> {
  const purpose = t.purpose as Purpose;
  const patient = must(await db.from("patients").select("full_name, phone, home_branch_id, preferred_language").eq("id", t.patient_id).single(), "Patient");
  const rows: LinkRows = {
    purpose,
    clinic: { name: "", phone: null },
    patient: { full_name: patient.full_name, phone: patient.phone, preferred_language: patient.preferred_language },
    otpVerified: codeEntered,
  };
  let branchId: string | null = patient.home_branch_id;
  const unlocked = !needsOtp(purpose) || rows.otpVerified;

  if (purpose === "appointment") {
    const a = must(await db.from("appointments")
      .select("id, branch_id, starts_at, ends_at, status, reschedule_requested_at, staff_members(display_name), procedures(name)")
      .eq("id", t.entity_id).single(), "Appointment");
    branchId = a.branch_id;
    rows.appointment = {
      id: a.id, starts_at: a.starts_at, ends_at: a.ends_at, status: a.status, reschedule_requested_at: a.reschedule_requested_at,
      dentist: (a as any).staff_members?.display_name ?? null, procedure: (a as any).procedures?.name ?? null,
    };
  } else if (purpose === "plan") {
    const p = must(await db.from("treatment_plans").select("branch_id, status, current_version").eq("id", t.entity_id).single(), "Treatment plan");
    branchId = p.branch_id;
    if (unlocked) {
      const v = must(await db.from("treatment_plan_versions").select("snapshot")
        .eq("plan_id", t.entity_id).eq("version", p.current_version).single(), "Plan version");
      rows.plan = { current_version: p.current_version, status: p.status, snapshot: v.snapshot };
    }
  } else if (purpose === "payment") {
    rows.invoices = (await openInvoices(db, t.patient_id)).filter((i) => i.outstanding_paise !== 0 || i.invoice_date >= recent());
  }

  if (unlocked && purpose !== "payment") {
    rows.procedures = must(
      await db.from("procedures").select("name, translations").eq("org_id", t.org_id).neq("translations", "{}"), "Procedures",
    ) as unknown as LinkRows["procedures"];
  }

  const branchQuery = db.from("branches").select(BRANCH_COLS).eq("org_id", t.org_id);
  const branch = must(await (branchId ? branchQuery.eq("id", branchId) : branchQuery.order("created_at")).limit(1).single(), "Clinic branch");
  rows.clinic = { name: branch.name, phone: branch.phone };
  if (purpose === "documents" && unlocked) rows.documents = await documents(db, t.patient_id, branch as unknown as BranchRow);
  return buildLinkView(rows);
}

const BRANCH_COLS = "name, phone, address, gstin, state_code, organizations(name)";

/**
 * Everything on the documents page, for the patient the link was sent to
 * (entity_id is the patient): after-care for visits completed in the last
 * 30 days, and prescriptions and bills from the last year.
 */
async function documents(db: Db, patientId: string, branch: BranchRow): Promise<DocumentRows> {
  const since = (days: number) => new Date(Date.now() - days * 86_400_000).toISOString();
  const [patient, visits, prescriptions, invoices] = await Promise.all([
    db.from("patients")
      .select("id, patient_code, full_name, gender, date_of_birth, medical_alerts(kind, description, active)")
      .eq("id", patientId).single(),
    db.from("appointments").select("starts_at, procedures(name, aftercare, translations)")
      .eq("patient_id", patientId).eq("status", "completed").gte("starts_at", since(30))
      .order("starts_at", { ascending: false }).limit(10),
    db.from("prescriptions")
      .select("id, created_at, notes, staff_members(display_name, registration_number), prescription_items(drug, dose, frequency, duration, instructions)")
      .eq("patient_id", patientId).gte("created_at", since(365))
      .order("created_at", { ascending: false }).limit(20),
    db.from("invoices")
      .select(`id, number, invoice_date, supply_type, place_of_supply, customer_gstin, branches(${BRANCH_COLS}), invoice_lines(description, sac_hsn, quantity, unit_price_paise, discount_paise, gst_rate_bps, taxable_paise, cgst_paise, sgst_paise, igst_paise)`)
      .eq("patient_id", patientId).eq("status", "issued").gte("invoice_date", since(365).slice(0, 10))
      .order("invoice_date", { ascending: false }).limit(20),
  ]);
  return {
    branch,
    patient: must(patient, "Patient") as unknown as DocumentRows["patient"],
    aftercare: (must(visits, "Visits") as unknown as DocumentRows["aftercare"]),
    prescriptions: must(prescriptions, "Prescriptions") as unknown as DocumentRows["prescriptions"],
    invoices: must(invoices, "Invoices") as unknown as DocumentRows["invoices"],
  };
}

/** Paid invoices from the last 90 days are still listed, so patients can see what they paid. */
function recent(): string {
  return new Date(Date.now() - 90 * 86_400_000).toISOString().slice(0, 10);
}
