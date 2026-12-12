// Invoice balances and Razorpay links, shared by payment-link and patient-link.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { account } from "./accounts.ts";
import { createPaymentLink, paymentLinkRequest } from "./razorpay.ts";

export interface InvoiceRow {
  id: string;
  org_id: string;
  branch_id: string;
  patient_id: string;
  number: string;
  invoice_date: string;
  total_paise: number;
  status: string;
}

/** total − captured payments (net of refunds) − credit notes, per invoice. Mirrors private.invoice_outstanding. */
export async function outstanding(db: SupabaseClient, invoices: InvoiceRow[]): Promise<Map<string, number>> {
  const ids = invoices.map((i) => i.id);
  const out = new Map(invoices.map((i) => [i.id, Number(i.total_paise)]));
  if (!ids.length) return out;
  const { data: pays, error: e1 } = await db.from("payments")
    .select("id, invoice_id, amount_paise, refunds(amount_paise)")
    .in("invoice_id", ids).eq("status", "captured");
  if (e1) throw e1;
  for (const p of pays ?? []) {
    const refunded = (p.refunds ?? []).reduce((s: number, r: any) => s + Number(r.amount_paise), 0);
    out.set(p.invoice_id, out.get(p.invoice_id)! - (Number(p.amount_paise) - refunded));
  }
  const { data: notes, error: e2 } = await db.from("credit_notes").select("invoice_id, amount_paise").in("invoice_id", ids);
  if (e2) throw e2;
  for (const c of notes ?? []) out.set(c.invoice_id, out.get(c.invoice_id)! - Number(c.amount_paise));
  return out;
}

/**
 * Creates (or reuses) a Razorpay link for what is due on [invoice] and records
 * it as a pending payment, paid into the clinic's own Razorpay account. [db]
 * must be the service client. Throws NoAccountError if the clinic has none.
 */
export async function linkForInvoice(
  db: SupabaseClient,
  invoice: InvoiceRow,
  amountPaise: number,
  now = new Date(),
): Promise<{ paymentId: string; url: string; amountPaise: number }> {
  const { data: open } = await db.from("payments")
    .select("id, payment_url, amount_paise")
    .eq("invoice_id", invoice.id).eq("status", "pending").eq("amount_paise", amountPaise)
    .order("received_at", { ascending: false }).limit(1).maybeSingle();
  if (open?.payment_url) return { paymentId: open.id, url: open.payment_url, amountPaise };

  const razorpay = await account(db, invoice.org_id, "razorpay");
  const [{ data: patient, error: pe }, { data: branch, error: be }] = await Promise.all([
    db.from("patients").select("full_name, phone").eq("id", invoice.patient_id).single(),
    db.from("branches").select("name").eq("id", invoice.branch_id).single(),
  ]);
  if (pe || be) throw pe ?? be;

  const link = await createPaymentLink(
    paymentLinkRequest({
      amountPaise,
      invoiceId: invoice.id,
      invoiceNumber: invoice.number,
      patientName: patient.full_name,
      phone: patient.phone,
      clinicName: branch.name,
      expireBy: new Date(now.getTime() + 15 * 86_400_000),
    }),
    razorpay.keyId,
    razorpay.keySecret,
  );

  const { data: row, error } = await db.from("payments").insert({
    org_id: invoice.org_id,
    branch_id: invoice.branch_id,
    patient_id: invoice.patient_id,
    invoice_id: invoice.id,
    amount_paise: amountPaise,
    method: "payment_link",
    status: "pending",
    gateway: "razorpay",
    gateway_ref: link.id,
    payment_url: link.short_url,
  }).select("id").single();
  if (error) throw error;
  return { paymentId: row.id, url: link.short_url, amountPaise };
}
