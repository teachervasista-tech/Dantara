// Razorpay webhook (payment_link.paid / .expired / .cancelled). Each clinic adds
// it in its own Razorpay dashboard at .../payment-webhook/<clinic id>, with the
// webhook secret it also saves in Settings → Accounts. No JWT: the signature is
// the authentication.
import { clinicFromUrl, findAccount } from "../_shared/accounts.ts";
import { serviceClient } from "../_shared/db.ts";
import { fail, json } from "../_shared/http.ts";
import { formatInr } from "../_shared/format.ts";
import { parseWebhook, verifyWebhookSignature } from "../_shared/razorpay.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail("POST only", 405);
  const clinic = clinicFromUrl(req.url);
  if (!clinic) return fail("Use the webhook address shown in Settings → Accounts", 404);
  const db = serviceClient();
  const razorpay = await findAccount(db, clinic, "razorpay");
  const raw = await req.text();
  if (!razorpay || !(await verifyWebhookSignature(raw, req.headers.get("x-razorpay-signature"), razorpay.webhookSecret))) {
    return fail("Bad signature", 401);
  }
  const event = parseWebhook(JSON.parse(raw));
  if (event.kind === "ignored") return json({ ok: true, ignored: event.event });

  // Only this clinic's payments: its key signed the event.
  const { data: payment } = await db.from("payments")
    .select("id, patient_id, status, amount_paise").eq("org_id", clinic).eq("gateway_ref", event.paymentLinkId).maybeSingle();
  if (!payment) return json({ ok: true, unknown_link: event.paymentLinkId }); // not ours; don't make Razorpay retry
  if (payment.status !== "pending") return json({ ok: true, already: payment.status }); // retries are normal

  if (event.kind === "paid") {
    if (event.amountPaise !== Number(payment.amount_paise)) {
      // accept_partial is off, so this should not happen; keep the money and flag it.
      console.error("payment-webhook amount mismatch", payment.id, event.amountPaise, payment.amount_paise);
    }
    const { error } = await db.from("payments").update({
      status: "captured",
      gateway_payment_id: event.paymentId,
      received_at: new Date().toISOString(),
    }).eq("id", payment.id).eq("status", "pending");
    if (error) {
      console.error("payment-webhook update", error);
      return fail("Could not record the payment", 500); // Razorpay retries
    }
    const { error: msgError } = await db.rpc("enqueue_message_service", {
      p_patient: payment.patient_id,
      p_key: "receipt",
      p_related_type: "payment",
      p_related_id: payment.id,
      p_vars: { amount: formatInr(Number(payment.amount_paise)) },
    });
    if (msgError) console.warn("payment-webhook receipt not queued:", msgError.message); // e.g. template switched off
    return json({ ok: true, captured: payment.id });
  }

  await db.from("payments").update({ status: "failed" }).eq("id", payment.id).eq("status", "pending");
  return json({ ok: true, closed: payment.id, status: event.status });
});
