// Run with: node --experimental-strip-types --test supabase/functions/_shared/
// (or `deno test`). Set UPDATE_FIXTURES=1 to rewrite the contract fixtures.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";

import { hmacSha256Hex, randomOtp, randomToken, sha256Hex, timingSafeEqual } from "./crypto.ts";
import { firstName, formatInr, formatIst, maskPhone } from "./format.ts";
import { pickTemplate, renderTemplate, templateVariables } from "./templates.ts";
import {
  isConfirm, isPermanentFailure, isStop, parseInbound, statusFor, templateMessage, toWhatsAppNumber, verifyMetaSignature,
  whatsAppLanguage, WhatsAppError,
} from "./whatsapp.ts";
import { parseSmsResponse, smsRequest } from "./sms.ts";
import { parseWebhook, paymentLinkRequest, verifyWebhookSignature } from "./razorpay.ts";
import { otpHash } from "./otp.ts";
import { approvedConsentLanguages, consentSha256, consentText, consentTranslations, shownConsentVersion } from "./consent.ts";
import { addressLine, buildLinkView, needsOtp, type BranchRow } from "./link_view.ts";
import { checkedTranslation, linkPurposeFor, messageVars } from "./message_vars.ts";
import { otpLanguage, otpMessage } from "./meta.ts";
import { clinicFromUrl, NoAccountError, razorpayAccount, smsAccount, whatsAppAccount } from "./accounts.ts";
import { linkExpiry, linkUrl, looksLikeToken, newLinkToken } from "./links.ts";
import { dbErrorMessage, statusForDbError } from "./http.ts";
import { isServerCall, publishableKey, secretKey } from "./keys.ts";

const fixture = (name: string) => new URL(`./fixtures/${name}`, import.meta.url);
const update = (globalThis as any).process?.env?.UPDATE_FIXTURES === "1";

function matchFixture(name: string, value: unknown) {
  const text = JSON.stringify(value, null, 2) + "\n";
  if (update) writeFileSync(fixture(name), text);
  assert.deepEqual(JSON.parse(readFileSync(fixture(name), "utf8")), value);
}

test("sha256 and hmac match known vectors", async () => {
  assert.equal(await sha256Hex("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
  assert.equal(
    await hmacSha256Hex("key", "The quick brown fox jumps over the lazy dog"),
    "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8",
  );
  assert.ok(timingSafeEqual("abc", "abc"));
  assert.ok(!timingSafeEqual("abc", "abd"));
  assert.ok(!timingSafeEqual("abc", "ab"));
});

test("tokens and codes look right", async () => {
  const t = randomToken();
  assert.ok(looksLikeToken(t), t);
  assert.notEqual(t, randomToken());
  assert.match(randomOtp(), /^\d{6}$/);
  const { token, sha256 } = await newLinkToken();
  assert.equal(sha256, await sha256Hex(token));
  assert.equal(linkUrl("https://p.example.in/", "abc"), "https://p.example.in/p/abc");
  assert.equal(linkExpiry("payment", new Date("2026-12-08T00:00:00Z")).toISOString(), "2026-12-23T00:00:00.000Z");
  assert.ok(!looksLikeToken("../etc"));
});

test("formatting for messages", () => {
  assert.equal(formatIst("2026-12-09T11:30:00Z"), "Wed 9 Dec, 5:00 PM");
  assert.equal(formatIst("2026-12-08T18:45:00Z"), "Wed 9 Dec, 12:15 AM");
  assert.equal(formatIst("2026-12-09T06:30:00Z"), "Wed 9 Dec, 12:00 PM");
  assert.equal(formatIst("2026-12-09T11:30:00Z", "te"), "బుధ 9 డిసెం, 5:00 PM");
  assert.equal(formatIst("2026-12-09T11:30:00Z", "xx"), "Wed 9 Dec, 5:00 PM");
  assert.equal(formatInr(600000), "₹6,000");
  assert.equal(formatInr(12345678), "₹1,23,456.78");
  assert.equal(formatInr(100), "₹1");
  assert.equal(formatInr(-5050), "-₹50.50");
  assert.equal(formatInr(1234567800), "₹1,23,45,678");
  assert.equal(firstName("  Asha  Rao "), "Asha");
  assert.equal(maskPhone("+91 98765 43210"), "********3210");
});

test("templates: variables in order of first use, rendering", () => {
  const body = "Hi {{name}}, your visit at {{clinic}} is on {{datetime}}. {{name}}, reply 1 to confirm.";
  assert.deepEqual(templateVariables(body), ["name", "clinic", "datetime"]);
  assert.equal(
    renderTemplate(body, { name: "Asha", clinic: "Smile", datetime: "Wed 9 Dec" }),
    "Hi Asha, your visit at Smile is on Wed 9 Dec. Asha, reply 1 to confirm.",
  );
});

test("message values", () => {
  const v = messageVars({
    patientName: "Asha Rao",
    clinicName: "Smile Dental",
    clinicPhone: "080 4000 1234",
    appointment: { starts_at: "2026-12-09T11:30:00Z", dentist: "Dr. Meera Iyer", procedure: "Root canal" },
    amountPaise: 600000,
    link: "https://p.example.in/p/x",
    extra: { reason: "6-month check-up" },
  });
  assert.deepEqual(v, {
    name: "Asha",
    clinic: "Smile Dental",
    phone: "080 4000 1234",
    datetime: "Wed 9 Dec, 5:00 PM",
    dentist: "Meera Iyer",
    procedure: "Root canal",
    amount: "₹6,000",
    link: "https://p.example.in/p/x",
    reason: "6-month check-up",
  });
  assert.equal(linkPurposeFor("plan_share", "See your plan: {{link}}"), "plan");
  assert.equal(linkPurposeFor("appointment_reminder", "Confirm or change: {{ link }}"), "appointment");
  assert.equal(linkPurposeFor("recall", "Call {{phone}}"), null);
  // No link in the wording: sent without a patient website.
  assert.equal(linkPurposeFor("appointment_confirmation", "Booked for {{datetime}}. Reply 1 to confirm."), null);
  assert.equal(linkPurposeFor("appointment_reminder", "Visit on {{datetime}}. Reply 1 to confirm."), null);
});

test("WhatsApp template message uses positional parameters", () => {
  const msg = templateMessage({
    to: "+91 98765 43210",
    templateName: "dantara_reminder",
    language: "hi",
    body: "Hi {{name}}, see you {{datetime}} at {{clinic}}. Hi again {{name}}",
    vars: { name: "Asha", datetime: "Wed 9 Dec,\n5:00 PM", clinic: "Smile" },
  }) as any;
  assert.equal(msg.to, "919876543210");
  assert.equal(msg.template.language.code, "hi");
  assert.deepEqual(
    msg.template.components[0].parameters.map((p: any) => p.text),
    ["Asha", "Wed 9 Dec, 5:00 PM", "Smile"],
  );
  assert.throws(() => templateMessage({ to: "9876543210", templateName: "t", language: "en", body: "{{amount}}", vars: {} }));
  assert.throws(() => toWhatsAppNumber("12345"));
});

test("WhatsApp webhooks: signature, statuses, replies", async () => {
  const raw = JSON.stringify({
    entry: [{
      changes: [{
        value: {
          metadata: { phone_number_id: "1111" },
          statuses: [{ id: "wamid.1", status: "delivered" }, { id: "wamid.2", status: "failed", errors: [{ title: "Re-engagement" }] }],
          messages: [{ from: "919876543210", text: { body: " STOP " } }, { from: "919876543210", button: { text: "1" } }],
        },
      }],
    }],
  });
  const sig = "sha256=" + (await hmacSha256Hex("app-secret", raw));
  assert.ok(await verifyMetaSignature(raw, sig, "app-secret"));
  assert.ok(!(await verifyMetaSignature(raw, sig, "other")));
  assert.ok(!(await verifyMetaSignature(raw, null, "app-secret")));
  const u = parseInbound(JSON.parse(raw));
  assert.deepEqual(u.statuses, [
    { providerId: "wamid.1", status: "delivered", error: undefined },
    { providerId: "wamid.2", status: "failed", error: "Re-engagement" },
  ]);
  assert.ok(isStop(u.messages[0].text));
  assert.ok(isConfirm(u.messages[1].text));
  assert.ok(!isStop("stop please"));
  assert.equal(statusFor("read"), "read");
  assert.equal(statusFor("deleted"), null);

  // One Meta app may serve several clinics: only this clinic's number counts.
  assert.equal(parseInbound(JSON.parse(raw), "1111").messages.length, 2);
  assert.deepEqual(parseInbound(JSON.parse(raw), "2222"), { statuses: [], messages: [] });
});

test("each clinic's own accounts", () => {
  const wa = whatsAppAccount({
    settings: { phone_number_id: "1111", verify_token: "v", otp_languages: ["en", "te"] },
    keys: { token: "EAA", app_secret: "s" },
  });
  assert.deepEqual(wa, {
    phoneNumberId: "1111", token: "EAA", appSecret: "s", verifyToken: "v", otpTemplate: "dantara_otp", otpLanguages: ["en", "te"],
  });
  assert.equal(whatsAppAccount({ settings: { phone_number_id: "1111" }, keys: { token: "EAA" } }), null, "no app secret");
  assert.equal(whatsAppAccount(null), null);
  assert.deepEqual(smsAccount({ settings: {}, keys: { auth_key: "k" } }), { authKey: "k" });
  assert.deepEqual(smsAccount({ settings: { otp_template_id: "t1" }, keys: { auth_key: "k" } }), { authKey: "k", otpTemplateId: "t1" });
  assert.equal(smsAccount({ settings: { otp_template_id: "t1" }, keys: {} }), null);
  assert.deepEqual(
    razorpayAccount({ settings: { key_id: "rzp_test_1" }, keys: { key_secret: "a", webhook_secret: "b" } }),
    { keyId: "rzp_test_1", keySecret: "a", webhookSecret: "b" },
  );
  assert.equal(razorpayAccount({ settings: { key_id: "rzp_test_1" }, keys: { key_secret: "a" } }), null, "no webhook secret");

  const code = otpMessage("919876543210", "123456", "te", wa!) as any;
  assert.equal(code.template.name, "dantara_otp");
  assert.equal(code.template.language.code, "te");
  assert.equal((otpMessage("919876543210", "123456", "hi", wa!) as any).template.language.code, "en", "Hindi not approved here");

  const id = "0b9c2a52-6f0e-4d8e-9a43-3c1d7e0f5a11";
  assert.equal(clinicFromUrl(`https://x.supabase.co/functions/v1/payment-webhook/${id}`), id);
  assert.equal(clinicFromUrl(`https://x.supabase.co/functions/v1/whatsapp-webhook/${id.toUpperCase()}/?hub.mode=subscribe`), id);
  assert.equal(clinicFromUrl("https://x.supabase.co/functions/v1/payment-webhook"), null);
  assert.equal(clinicFromUrl("https://x.supabase.co/functions/v1/payment-webhook/not-a-clinic"), null);

  // A clinic without the account: the WhatsApp message falls back to SMS at once.
  assert.ok(isPermanentFailure(new NoAccountError("whatsapp")));
});

test("Razorpay payment links and webhooks", async () => {
  const body = paymentLinkRequest({
    amountPaise: 600000,
    invoiceId: "inv-1",
    invoiceNumber: "KRMC/26-27/0007",
    patientName: "Asha Rao",
    phone: "+91 98765 43210",
    clinicName: "Smile Dental",
    expireBy: new Date("2026-12-23T00:00:00Z"),
  }) as any;
  assert.equal(body.amount, 600000);
  assert.equal(body.customer.contact, "+919876543210");
  assert.equal(body.notes.invoice_id, "inv-1");
  assert.equal(body.expire_by, 1797984000);
  assert.deepEqual(body.notify, { sms: false, email: false });
  assert.throws(() => paymentLinkRequest({ ...body, amountPaise: 50 } as any));

  const raw = JSON.stringify({
    event: "payment_link.paid",
    payload: {
      payment_link: { entity: { id: "plink_1", amount: 600000, amount_paid: 600000, status: "paid" } },
      payment: { entity: { id: "pay_1", amount: 600000, method: "upi" } },
    },
  });
  const sig = await hmacSha256Hex("whsec", raw);
  assert.ok(await verifyWebhookSignature(raw, sig, "whsec"));
  assert.ok(!(await verifyWebhookSignature(raw, sig.replace(/.$/, "0"), "whsec")) || sig.endsWith("0"));
  assert.ok(!(await verifyWebhookSignature(raw, null, "whsec")));
  assert.deepEqual(parseWebhook(JSON.parse(raw)), {
    kind: "paid", paymentLinkId: "plink_1", paymentId: "pay_1", amountPaise: 600000, method: "upi",
  });
  assert.deepEqual(
    parseWebhook({ event: "payment_link.expired", payload: { payment_link: { entity: { id: "plink_2", status: "expired" } } } }),
    { kind: "closed", paymentLinkId: "plink_2", status: "expired" },
  );
  assert.deepEqual(parseWebhook({ event: "payment.captured" }), { kind: "ignored", event: "payment.captured" });
});

test("one-time codes are bound to their link", async () => {
  assert.equal(await otpHash("tok", " 123456 "), await otpHash("tok", "123456"), "spaces around a typed code do not matter");
  assert.notEqual(await otpHash("other-token", "123456"), await otpHash("tok", "123456"));
});

test("consent text matches the clinic app (shared hash fixture)", async () => {
  assert.match(consentText("treatment_plan", "v1"), /^The dentist has explained/);
  assert.throws(() => consentText("treatment_plan", "v9"));
  matchFixture("consent_hashes.json", { "treatment_plan/v1": await consentSha256("treatment_plan", "v1"),
    "treatment_plan/v1-te": await consentSha256("treatment_plan", "v1-te"),
  });
});

test("consent in another language only once approved", () => {
  assert.deepEqual(approvedConsentLanguages, [], "the clinic has not approved the Telugu wording yet");
  assert.deepEqual(consentTranslations("treatment_plan", "v1"), {});
  assert.equal(shownConsentVersion("treatment_plan", "v1", undefined), "v1");
  assert.equal(shownConsentVersion("treatment_plan", "v1", "v1"), "v1");
  assert.equal(shownConsentVersion("treatment_plan", "v1", "v1-te"), null, "a draft cannot be agreed to");
  assert.equal(shownConsentVersion("treatment_plan", "v1", { a: 1 }), null);

  assert.deepEqual(consentTranslations("treatment_plan", "v1", ["te", "hi"]), {
    te: { version: "v1-te", text: consentText("treatment_plan", "v1-te") },
  }, "a language without wording is left out");
  assert.equal(shownConsentVersion("treatment_plan", "v1", "v1-te", ["te"]), "v1-te");
  assert.equal(shownConsentVersion("treatment_plan", "v1", "v1-hi", ["te"]), null);
});

test("message language: the patient's when it is on, otherwise English", () => {
  const en = { language: "en", active: true, sms_template_id: "e1", sms_body: "x" };
  const te = { language: "te", active: true, sms_template_id: null as string | null, sms_body: "y" };
  assert.equal(pickTemplate([en, te], "te", false), te);
  assert.equal(pickTemplate([en, { ...te, active: false }], "te", false), en, "a draft is never sent");
  assert.equal(pickTemplate([en, te], "hi", false), en);
  assert.equal(pickTemplate([en, te], "te", true), en, "no Telugu SMS registered yet");
  assert.equal(pickTemplate([en, { ...te, sms_template_id: "t1" }], "te", true)?.language, "te");
  assert.equal(pickTemplate([{ ...en, active: false }], "te", false), undefined);

  assert.equal(whatsAppLanguage("te"), "te");
  assert.equal(whatsAppLanguage("xx"), "en");
  // A code in a language WhatsApp has not approved would lock the patient out.
  assert.equal(otpLanguage("te"), "en");
  assert.equal(otpLanguage("hi", ["en", "hi"]), "hi");
  assert.equal(otpLanguage("te", ["en", "hi", "te"]), "te");
});

test("treatment names in messages: only checked translations", () => {
  const t = { te: { name: " రూట్ కెనాల్ ", aftercare: "", checked: true } };
  assert.deepEqual(checkedTranslation(t, "te"), { name: "రూట్ కెనాల్", aftercare: "" });
  assert.equal(checkedTranslation({ te: { ...t.te, checked: false } }, "te"), null);
  assert.equal(checkedTranslation({ te: { name: "x" } }, "te"), null);
  assert.equal(checkedTranslation(null, "te"), null);
  const v = messageVars({
    patientName: "Asha Rao", clinicName: "Smile", clinicPhone: "1", language: "te",
    names: { "Root canal": "రూట్ కెనాల్" },
    appointment: { starts_at: "2026-12-09T11:30:00Z", procedure: "Root canal" },
    extra: { reason: "6-month check-up" },
  });
  assert.equal(v.procedure, "రూట్ కెనాల్");
  assert.equal(v.datetime, "బుధ 9 డిసెం, 5:00 PM");
  assert.equal(v.reason, "6-month check-up");
});

const snapshot = JSON.parse(readFileSync(fixture("plan_snapshot.json"), "utf8"));
const rows = {
  purpose: "plan" as const,
  clinic: { name: "Smile Dental", phone: "080 4000 1234" },
  patient: { full_name: "Asha Rao", phone: "+919876543210" },
  otpVerified: true,
  plan: { current_version: 1, status: "presented", snapshot },
};

test("link view hides the plan until the code is entered", () => {
  assert.ok(needsOtp("plan"));
  assert.ok(!needsOtp("appointment"));
  assert.deepEqual(buildLinkView({ ...rows, otpVerified: false }), {
    purpose: "plan",
    clinic: { name: "Smile Dental", phone: "080 4000 1234" },
    patient_first_name: "Asha",
    language: "en",
    otp_required: true,
    otp_phone: "********3210",
  });
});

test("link view fixtures read by the patient web (Dart contract test)", () => {
  matchFixture("plan_link_view.json", buildLinkView(rows));
  matchFixture("appointment_link_view.json", buildLinkView({
    purpose: "appointment",
    clinic: { name: "Smile Dental", phone: null },
    patient: { full_name: "Asha Rao", phone: "9876543210" },
    otpVerified: false,
    appointment: {
      id: "a1", starts_at: "2026-12-09T11:30:00Z", ends_at: "2026-12-09T12:00:00Z", status: "booked",
      dentist: "Dr. Meera Iyer", procedure: "Root canal", reschedule_requested_at: null,
    },
  }));
  matchFixture("payment_link_view.json", buildLinkView({
    purpose: "payment",
    clinic: { name: "Smile Dental", phone: "080 4000 1234" },
    patient: { full_name: "Asha Rao", phone: "9876543210" },
    otpVerified: false,
    invoices: [
      { number: "KRMC/26-27/0007", invoice_date: "2026-12-08", total_paise: 600000, outstanding_paise: 350000 },
      { number: "KRMC/26-27/0003", invoice_date: "2026-11-20", total_paise: 150000, outstanding_paise: -2000 },
    ],
  }));
});

test("link view in Telugu: the patient's language, and only checked names that the page shows", () => {
  const name = snapshot.plan.items[0].description;
  const te = (checked: boolean) => ({ te: { name: "తెలుగు పేరు", aftercare: "", checked } });
  const patient = { ...rows.patient, preferred_language: "te" };
  const procedures = [{ name, translations: te(true) }, { name: "Not on this plan", translations: te(true) }];
  const v = buildLinkView({ ...rows, patient, procedures }) as any;
  assert.equal(v.language, "te");
  assert.deepEqual(v.names, { te: { [name]: "తెలుగు పేరు" } });
  assert.equal(v.plan.consent.translations, undefined, "draft consent wording is not sent");
  assert.equal((buildLinkView({ ...rows, patient, procedures: [{ name, translations: te(false) }] }) as any).names, undefined);
  const locked = buildLinkView({ ...rows, patient, procedures, otpVerified: false }) as any;
  assert.equal(locked.language, "te");
  assert.equal(locked.names, undefined, "names would show the treatment before the code");
  matchFixture("telugu_link_view.json", v);
});

const branch: BranchRow = {
  name: "Koramangala",
  phone: "080 4000 1234",
  address: { line1: "12, 5th Block", line2: "", city: "Bengaluru", pin: "560095" },
  gstin: null,
  state_code: "29",
  organizations: { name: "Smile Dental" },
};
const documentRows = {
  purpose: "documents" as const,
  clinic: { name: "Koramangala", phone: "080 4000 1234" },
  patient: { full_name: "Asha Rao", phone: "9876543210" },
  otpVerified: true,
  documents: {
    branch,
    patient: {
      id: "p1", patient_code: "P-0042", full_name: "Asha Rao", gender: "female", date_of_birth: "1990-04-12",
      medical_alerts: [
        { kind: "allergy", description: "Penicillin", active: true },
        { kind: "allergy", description: "Latex", active: false },
        { kind: "condition", description: "Diabetes", active: true },
      ],
    },
    aftercare: [
      // 19:30 UTC is the next morning in India.
      { starts_at: "2026-12-08T19:30:00Z", procedures: { name: "Simple extraction", aftercare: "Bite on the gauze.\n\nNo straws for 24 hours.\n" } },
      { starts_at: "2026-12-09T04:00:00Z", procedures: { name: "Simple extraction", aftercare: "Bite on the gauze." } },
      { starts_at: "2026-12-07T05:00:00Z", procedures: { name: "Consultation", aftercare: null } },
      { starts_at: "2026-12-07T05:00:00Z", procedures: null },
    ],
    prescriptions: [
      {
        id: "rx1", created_at: "2026-12-09T05:10:00Z", notes: null,
        staff_members: { display_name: "Dr. Meera Iyer", registration_number: "KA-12345" },
        prescription_items: [
          { drug: "Amoxicillin 500 mg", dose: "1 capsule", frequency: "three times a day", duration: "5 days", instructions: "after food" },
          { drug: "Ibuprofen 400 mg", dose: null, frequency: null, duration: null, instructions: null },
        ],
      },
      { id: "rx-empty", created_at: "2026-12-01T05:10:00Z", notes: "draft", staff_members: null, prescription_items: [] },
    ],
    invoices: [
      {
        id: "i1", number: "KRMC/26-27/0007", invoice_date: "2026-12-09", supply_type: "intra_state", place_of_supply: "29",
        customer_gstin: null, branches: { ...branch, gstin: "29ABCDE1234F1Z5" },
        invoice_lines: [
          {
            description: "Simple extraction (36)", sac_hsn: "999312", quantity: 1, unit_price_paise: 100000, discount_paise: 0,
            gst_rate_bps: 0, taxable_paise: 100000, cgst_paise: 0, sgst_paise: 0, igst_paise: 0,
          },
          {
            description: "Teeth whitening", sac_hsn: "999722", quantity: 1, unit_price_paise: 1000000, discount_paise: 100000,
            gst_rate_bps: 1800, taxable_paise: 900000, cgst_paise: 81000, sgst_paise: 81000, igst_paise: 0,
          },
        ],
      },
    ],
  },
};

test("documents link view: nothing until the code, then after-care, prescriptions and bills", () => {
  assert.ok(needsOtp("documents"));
  const locked = buildLinkView({ ...documentRows, otpVerified: false });
  assert.equal(locked.otp_required, true);
  assert.equal(locked.documents, undefined);

  const v = buildLinkView(documentRows) as any;
  assert.deepEqual(v.documents.clinic, {
    name: "Smile Dental", branch: "Koramangala", address: "12, 5th Block, Bengaluru, 560095",
    phone: "080 4000 1234", gstin: null, state_code: "29",
  });
  assert.deepEqual(v.documents.patient.allergies, ["Penicillin"]);
  // One note per procedure per day (India time); procedures without after-care are left out.
  assert.deepEqual(v.documents.aftercare, [
    { procedure: "Simple extraction", date: "2026-12-09", text: "Bite on the gauze.\n\nNo straws for 24 hours." },
  ]);
  assert.deepEqual(v.documents.prescriptions.map((p: any) => p.id), ["rx1"]);
  assert.equal(v.documents.invoices[0].seller.gstin, "29ABCDE1234F1Z5");
  assert.equal(addressLine(null), "");
  matchFixture("documents_link_view.json", v);

  const withTelugu = (checked: boolean) => (buildLinkView({
    ...documentRows,
    documents: {
      ...documentRows.documents,
      aftercare: [{
        starts_at: "2026-12-09T04:00:00Z",
        procedures: {
          name: "Simple extraction", aftercare: "Bite on the gauze.",
          translations: { te: { name: "పన్ను తీయడం", aftercare: "గాజ్‌ను కొరికి పట్టుకోండి.", checked } },
        },
      }],
    },
  }) as any).documents.aftercare[0];
  assert.deepEqual(withTelugu(true).translations, { te: "గాజ్‌ను కొరికి పట్టుకోండి." });
  assert.equal(withTelugu(false).translations, undefined);
});

test("SMS: MSG91 template request with only the variables the wording uses", () => {
  const body = "Reminder: {{name}}, your visit at {{clinic}} is on {{datetime}}. Confirm or change: {{link}}";
  const vars = {
    name: "Asha", clinic: "Smile Dental", datetime: "Wed 9 Dec, 5:00 PM", link: "https://p.example/p/abc",
    phone: "080 4000 1234", amount: "₹500",
  };
  assert.deepEqual(smsRequest({ templateId: "65f1c0a2", to: "+91 98765 43210", body, vars }), {
    template_id: "65f1c0a2",
    short_url: "0",
    recipients: [{
      mobiles: "919876543210", name: "Asha", clinic: "Smile Dental", datetime: "Wed 9 Dec, 5:00 PM", link: "https://p.example/p/abc",
    }],
  });
  // Values are one line and kept short for DLT.
  const long = smsRequest({ templateId: "t1", to: "9876543210", body: "{{reason}}", vars: { reason: `a\n b ${"x".repeat(200)}` } });
  assert.equal((long.recipients as any)[0].reason.length, 100);
  assert.ok((long.recipients as any)[0].reason.startsWith("a b x"));
  assert.throws(() => smsRequest({ templateId: "t1", to: "9876543210", body: "{{amount}}", vars: {} }), /Missing SMS value: amount/);
  assert.throws(() => smsRequest({ templateId: "t1", to: "12345", body: "hi", vars: {} }), /Not an Indian mobile/);
  // The one-time code template has a single ##otp## variable.
  assert.deepEqual((smsRequest({ templateId: "otp1", to: "9876543210", body: "{{otp}}", vars: { otp: "123456" } }).recipients as any)[0],
    { mobiles: "919876543210", otp: "123456" });
});

test("SMS: MSG91 answers", () => {
  assert.deepEqual(parseSmsResponse(200, { type: "success", message: "3663686f6e6531363238" }), { id: "3663686f6e6531363238" });
  assert.throws(() => parseSmsResponse(200, { type: "error", message: "Template id is not valid" }), /SMS not sent: Template id is not valid/);
  assert.throws(() => parseSmsResponse(401, {}), /SMS not sent: HTTP 401/);
});

test("WhatsApp failures that go straight to SMS instead of retrying", () => {
  assert.ok(isPermanentFailure(new WhatsAppError("Message undeliverable", 131026)));
  assert.ok(isPermanentFailure(new WhatsAppError("Recipient phone number not in allowed list", 131030)));
  assert.ok(isPermanentFailure(new Error("Not an Indian mobile number: 12345")));
  assert.ok(!isPermanentFailure(new WhatsAppError("Rate limit hit", 130429)));
  assert.ok(!isPermanentFailure(new WhatsAppError("Unknown")));
  assert.ok(!isPermanentFailure(new Error("fetch failed")));
});

test("database errors: our messages shown, internals hidden", () => {
  assert.equal(statusForDbError("42501"), 403);
  assert.equal(statusForDbError("22000"), 409);
  assert.equal(dbErrorMessage({ code: "22000", message: "this link has expired" }), "this link has expired");
  assert.equal(dbErrorMessage({ code: "XX000", message: "relation foo" }), "Something went wrong. Please try again.");
});

const settings = (values: Record<string, string>) => (name: string) => values[name] || undefined;
const legacyKeys = { SUPABASE_ANON_KEY: "eyJ.anon", SUPABASE_SERVICE_ROLE_KEY: "eyJ.service" };
const newKeys = {
  SUPABASE_PUBLISHABLE_KEYS: '{"default":"sb_publishable_a"}',
  SUPABASE_SECRET_KEYS: '{"schedule":"sb_secret_b","default":"sb_secret_a"}',
};

test("the new Supabase keys are used when the project has them, the legacy ones if not", () => {
  for (const values of [newKeys, { ...legacyKeys, ...newKeys }]) {
    assert.equal(secretKey(settings(values)), "sb_secret_a");
    assert.equal(publishableKey(settings(values)), "sb_publishable_a");
  }
  assert.equal(secretKey(settings({ SUPABASE_SECRET_KEYS: '{"schedule":"sb_secret_b"}' })), "sb_secret_b");
  for (const none of ["", "{}", "null", "[]", "not json", '{"default":""}', '{"default":null}']) {
    const read = settings({ ...legacyKeys, SUPABASE_PUBLISHABLE_KEYS: none, SUPABASE_SECRET_KEYS: none });
    assert.equal(secretKey(read), "eyJ.service", none);
    assert.equal(publishableKey(read), "eyJ.anon", none);
  }
  assert.throws(() => secretKey(settings({})), /SUPABASE_SECRET_KEYS/);
  assert.throws(() => publishableKey(settings({})), /SUPABASE_PUBLISHABLE_KEYS/);
});

test("only a holder of a secret key may run the message queue", () => {
  const call = (headers: Record<string, string>, values: Record<string, string>) =>
    isServerCall(new Headers(headers), settings(values));
  const both = { ...legacyKeys, ...newKeys };

  assert.ok(call({ authorization: "Bearer eyJ.service" }, legacyKeys));
  assert.ok(call({ authorization: "Bearer eyJ.service" }, both), "the old schedule keeps working during the switch");
  assert.ok(call({ apikey: "sb_secret_a" }, both));
  assert.ok(call({ apikey: "sb_secret_b" }, newKeys), "a key made only for the schedule");
  const schedule = "s".repeat(32);
  assert.ok(call({ "x-schedule-secret": schedule }, { ...both, SCHEDULE_SECRET: schedule }));
  assert.ok(!call({ "x-schedule-secret": "t".repeat(32) }, { ...both, SCHEDULE_SECRET: schedule }));
  assert.ok(!call({ "x-schedule-secret": "short" }, { ...both, SCHEDULE_SECRET: "short" }), "too short to be safe");
  assert.ok(!call({ apikey: schedule }, { ...both, SCHEDULE_SECRET: schedule }), "it is not a Supabase key");

  const refused: Record<string, string>[] = [
    {}, { apikey: "" }, { authorization: "" }, { authorization: "Bearer " }, { authorization: "Bearer undefined" },
    { apikey: "sb_publishable_a" }, { authorization: "Bearer eyJ.anon" }, { apikey: "sb_secret_c" },
    { apikey: "schedule" }, { "x-schedule-secret": "" }, { "x-schedule-secret": "undefined" }, { authorization: "Bearer sb_secret_a" },
  ];
  const settingsToRefuse: Record<string, string>[] = [
    {}, legacyKeys, newKeys, both, { SUPABASE_SECRET_KEYS: '{"default":""}' },
  ];
  for (const headers of refused) {
    for (const values of settingsToRefuse) {
      assert.ok(!call(headers, values), JSON.stringify(headers));
    }
  }
});
