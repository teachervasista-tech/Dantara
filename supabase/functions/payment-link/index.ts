// With a staff member's JWT:
//   POST { invoice_id, amount_paise?, send_whatsapp? }  creates a Razorpay link for
//        what is due (or part of it) and optionally queues it on WhatsApp;
//   POST { action: "cancel", payment_id }                cancels an unpaid link.
import { account, NoAccountError } from "../_shared/accounts.ts";
import { linkForInvoice, outstanding, type InvoiceRow } from "../_shared/billing.ts";
import { serviceClient, userClient } from "../_shared/db.ts";
import { dbErrorMessage, fail, json, preflight, statusForDbError } from "../_shared/http.ts";
import { formatInr } from "../_shared/format.ts";
import { cancelPaymentLink } from "../_shared/razorpay.ts";

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  if (req.method !== "POST") return fail("POST only", 405);

  const asStaff = userClient(req);
  const { data: auth } = await asStaff.auth.getUser();
  if (!auth?.user) return fail("Sign in again", 401);

  let body: { action?: string; payment_id?: string; invoice_id?: string; amount_paise?: number; send_whatsapp?: boolean };
  try {
    body = await req.json();
  } catch {
    return fail("Send JSON");
  }
  if (body.action === "cancel") return cancel(asStaff, body.payment_id);
  if (typeof body.invoice_id !== "string") return fail("invoice_id is required");

  // Reading through RLS proves the caller works for this clinic.
  const { data: invoice } = await asStaff.from("invoices")
    .select("id, org_id, branch_id, patient_id, number, invoice_date, total_paise, status")
    .eq("id", body.invoice_id).maybeSingle<InvoiceRow>();
  if (!invoice) return fail("Invoice not found", 404);
  if (invoice.status !== "issued") return fail("This invoice is cancelled", 409);

  const db = serviceClient();
  try {
    const due = (await outstanding(db, [invoice])).get(invoice.id)!;
    const amount = body.amount_paise ?? due;
    if (!Number.isInteger(amount) || amount < 100) return fail("Amount must be at least ₹1", 422);
    if (amount > due) return fail(`Only ${formatInr(Math.max(due, 0))} is due on this invoice`, 422);

    const link = await linkForInvoice(db, invoice, amount);
    let messageStatus: string | null = null;
    if (body.send_whatsapp) {
      const { data: msg, error } = await asStaff.rpc("queue_message", {
        p_patient: invoice.patient_id,
        p_key: "payment_link",
        p_related_type: "payment",
        p_related_id: link.paymentId, // the database reads the link from this payment
      });
      if (error) return fail(dbErrorMessage(error), statusForDbError(error.code));
      messageStatus = msg?.status ?? null;
    }
    return json({ payment_id: link.paymentId, url: link.url, amount_paise: amount, message_status: messageStatus });
  } catch (e) {
    if (e instanceof NoAccountError) return fail(noRazorpay, 409);
    console.error("payment-link", e);
    return fail("Could not create the payment link. Check the Razorpay keys and try again.", 502);
  }
});

const noRazorpay = "This clinic has not added its Razorpay account. An owner can add it in Settings → Accounts.";

async function cancel(asStaff: ReturnType<typeof userClient>, paymentId: unknown): Promise<Response> {
  if (typeof paymentId !== "string") return fail("payment_id is required");
  const { data: p } = await asStaff.from("payments").select("id, org_id, status, gateway_ref").eq("id", paymentId).maybeSingle();
  if (!p) return fail("Payment not found", 404);
  if (p.status !== "pending" || !p.gateway_ref) return fail("Only an unpaid link can be cancelled", 409);
  try {
    const razorpay = await account(serviceClient(), p.org_id, "razorpay");
    await cancelPaymentLink(p.gateway_ref, razorpay.keyId, razorpay.keySecret);
  } catch (e) {
    if (e instanceof NoAccountError) return fail(noRazorpay, 409);
    console.error("payment-link cancel", e);
    return fail("Razorpay did not cancel the link; it may have just been paid. Refresh in a minute.", 409);
  }
  const { error } = await asStaff.from("payments").update({ status: "failed" }).eq("id", p.id).eq("status", "pending");
  if (error) return fail(dbErrorMessage(error), statusForDbError(error.code));
  return json({ cancelled: p.id });
}
