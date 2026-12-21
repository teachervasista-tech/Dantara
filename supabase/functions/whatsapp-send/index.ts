// Drains the message queue, WhatsApp and SMS. Called every minute by pg_cron
// (see README) with the schedule's secret. For each queued message: re-check
// consent, create the patient link if the template carries one, fill in the
// template, send. A WhatsApp message that fails for good is queued again as an
// SMS by the database (see the sms_fallback migration).
import { accountCache } from "../_shared/accounts.ts";
import { serviceClient, must } from "../_shared/db.ts";
import { env, fail, json } from "../_shared/http.ts";
import { isServerCall } from "../_shared/keys.ts";
import { linkExpiry, linkUrl, newLinkToken } from "../_shared/links.ts";
import { checkedTranslation, linkPurposeFor, messageVars, type MessageContext } from "../_shared/message_vars.ts";
import { sendWhatsApp } from "../_shared/meta.ts";
import { sendSms, smsRequest } from "../_shared/sms.ts";
import { pickTemplate, renderTemplate } from "../_shared/templates.ts";
import { isPermanentFailure, templateMessage } from "../_shared/whatsapp.ts";

const BATCH = 50;
const MAX_ATTEMPTS = 3;

type Db = ReturnType<typeof serviceClient>;
type Accounts = ReturnType<typeof accountCache>;

Deno.serve(async (req) => {
  if (!isServerCall(req.headers)) return fail("Not allowed", 403);
  const db = serviceClient();
  const { data: queue, error } = await db.from("message_log")
    .select("*").eq("status", "queued").lte("send_after", new Date().toISOString()).lt("attempts", MAX_ATTEMPTS)
    .order("send_after").limit(BATCH);
  if (error) return fail(error.message, 500);

  // Each message goes out from its own clinic's account.
  const accounts = accountCache(db);
  const results: Record<string, number> = { sent: 0, failed: 0, skipped: 0, retry: 0 };
  for (const msg of queue ?? []) {
    // Claim the row so two runs never send it twice.
    const { data: claimed } = await db.from("message_log")
      .update({ attempts: msg.attempts + 1, updated_at: new Date().toISOString() })
      .eq("id", msg.id).eq("status", "queued").eq("attempts", msg.attempts).select("id").maybeSingle();
    if (!claimed) continue;
    try {
      results[await sendOne(db, accounts, msg)]++;
    } catch (e) {
      const attempts = msg.attempts + 1;
      const final = attempts >= MAX_ATTEMPTS || isPermanentFailure(e);
      await db.from("message_log").update({
        status: final ? "failed" : "queued",
        error: String((e as Error).message ?? e).slice(0, 500),
        send_after: new Date(Date.now() + 5 * 60_000 * attempts).toISOString(),
        updated_at: new Date().toISOString(),
      }).eq("id", msg.id);
      results[final ? "failed" : "retry"]++;
    }
  }
  return json(results);
});

async function sendOne(db: Db, accounts: Accounts, msg: any): Promise<"sent" | "skipped"> {
  const patient = must(await db.from("patients")
    .select("id, org_id, full_name, phone, preferred_language, home_branch_id").eq("id", msg.patient_id).single(), "Patient");

  // Consent may have been withdrawn, or the patient may have replied STOP, since
  // queuing. SMS needs consent wording that names SMS (v2 on), and STOP on
  // either channel stops SMS too.
  const sms = msg.channel === "sms";
  let consentQuery = db.from("consents").select("id", { count: "exact", head: true })
    .eq("patient_id", patient.id).eq("purpose", "whatsapp_messages").is("withdrawn_at", null);
  if (sms) consentQuery = consentQuery.neq("version", "v1");
  let optOutQuery = db.from("opt_outs").select("phone", { count: "exact", head: true })
    .eq("org_id", patient.org_id).eq("phone", patient.phone);
  if (!sms) optOutQuery = optOutQuery.eq("channel", "whatsapp");
  const [{ count: consents }, { count: optOuts }] = await Promise.all([consentQuery, optOutQuery]);
  if (!consents || optOuts) {
    await db.from("message_log").update({ status: "skipped_no_consent", updated_at: new Date().toISOString() }).eq("id", msg.id);
    return "skipped";
  }

  const templates = await db.from("message_templates").select("wa_template_name, language, body_preview, active, sms_template_id, sms_body")
    .eq("org_id", msg.org_id).eq("key", msg.template_key);
  const template = pickTemplate(templates.data ?? [], patient.preferred_language, sms);
  if (!template) throw new Error(`The ${msg.template_key} template is switched off`);

  const ctx: MessageContext = { patientName: patient.full_name, clinicName: "", clinicPhone: "", extra: msg.vars ?? {}, language: template.language };
  let branchId: string | null = patient.home_branch_id;

  if (msg.related_type === "appointment" && msg.related_id) {
    const a = must(await db.from("appointments")
      .select("starts_at, branch_id, staff_members(display_name), procedures(name)").eq("id", msg.related_id).single(), "Appointment");
    ctx.appointment = { starts_at: a.starts_at, dentist: (a as any).staff_members?.display_name, procedure: (a as any).procedures?.name };
    branchId = a.branch_id;
  } else if (msg.related_type === "treatment_plan" && msg.related_id) {
    const p = must(await db.from("treatment_plans")
      .select("branch_id, staff_members(display_name)").eq("id", msg.related_id).single(), "Treatment plan");
    branchId = p.branch_id;
    ctx.dentist = (p as any).staff_members?.display_name ?? null;
  } else if (msg.related_type === "payment" && msg.related_id) {
    const p = must(await db.from("payments").select("branch_id, amount_paise").eq("id", msg.related_id).single(), "Payment");
    branchId = p.branch_id;
    ctx.amountPaise = Number(p.amount_paise);
  } else if (msg.related_type === "invoice" && msg.related_id) {
    const i = must(await db.from("invoices").select("branch_id, total_paise").eq("id", msg.related_id).single(), "Invoice");
    branchId = i.branch_id;
    ctx.amountPaise = Number(i.total_paise);
  }

  const branchQuery = db.from("branches").select("name, phone").eq("org_id", msg.org_id);
  const branch = must(await (branchId ? branchQuery.eq("id", branchId) : branchQuery.order("created_at")).limit(1).single(), "Clinic branch");
  ctx.clinicName = branch.name;
  ctx.clinicPhone = branch.phone ?? "";

  // A link to the patient page, if the wording has one and the message does not already carry it (Razorpay).
  const purpose = linkPurposeFor(msg.template_key, (sms ? template.sms_body : template.body_preview) ?? "");
  if (purpose && !msg.vars?.link) {
    const entityId = purpose === "payment" || purpose === "documents" ? patient.id : msg.related_id;
    if (entityId) {
      const { token, sha256 } = await newLinkToken();
      const { error } = await db.from("patient_access_tokens").insert({
        org_id: msg.org_id, patient_id: patient.id, purpose, entity_id: entityId,
        token_sha256: sha256, expires_at: linkExpiry(purpose, new Date()).toISOString(),
      });
      if (error) throw error;
      ctx.link = linkUrl(env("PATIENT_WEB_URL"), token);
    }
  }

  if (template.language !== "en") {
    const { data, error } = await db.from("procedures").select("name, translations").eq("org_id", msg.org_id).neq("translations", "{}");
    if (error) throw error;
    ctx.names = Object.fromEntries((data ?? []).flatMap((p) => {
      const name = checkedTranslation(p.translations, template.language)?.name;
      return name ? [[p.name, name]] : [];
    }));
  }

  const vars = messageVars(ctx);
  let sent: { id: string };
  let wording: string;
  if (sms) {
    if (!template.sms_template_id || !template.sms_body) throw new Error(`The ${msg.template_key} message has no SMS template`);
    wording = template.sms_body;
    const account = await accounts(msg.org_id, "sms");
    sent = await sendSms(smsRequest({ templateId: template.sms_template_id, to: msg.to_phone, body: wording, vars }), account.authKey);
  } else {
    wording = template.body_preview;
    sent = await sendWhatsApp(await accounts(msg.org_id, "whatsapp"), templateMessage({
      to: msg.to_phone, templateName: template.wa_template_name, language: template.language, body: wording, vars,
    }));
  }
  // The rendered body keeps the link out of the log: it is a key to the patient's page.
  const body = renderTemplate(wording, { ...vars, ...(vars.link ? { link: "[link]" } : {}) });
  await db.from("message_log").update({
    status: "sent", provider_message_id: sent.id || null, body, error: null, updated_at: new Date().toISOString(),
  }).eq("id", msg.id);
  return "sent";
}
