// Razorpay payment links and webhooks. https://razorpay.com/docs/api/payments/payment-links/
import { hmacSha256Hex, timingSafeEqual } from "./crypto.ts";

export interface PaymentLinkInput {
  amountPaise: number;
  invoiceId: string;
  invoiceNumber: string;
  patientName: string;
  phone: string; // 10-digit Indian mobile
  clinicName: string;
  callbackUrl?: string;
  expireBy?: Date;
}

/** Body for POST /v1/payment_links. Amount is in paise. */
export function paymentLinkRequest(i: PaymentLinkInput): Record<string, unknown> {
  if (!Number.isInteger(i.amountPaise) || i.amountPaise < 100) {
    throw new Error("Razorpay needs at least ₹1 in whole paise");
  }
  return {
    amount: i.amountPaise,
    currency: "INR",
    accept_partial: false,
    reference_id: i.invoiceNumber,
    description: `${i.clinicName} — invoice ${i.invoiceNumber}`.slice(0, 2048),
    customer: { name: i.patientName, contact: `+91${i.phone.replace(/\D/g, "").slice(-10)}` },
    notify: { sms: false, email: false }, // we send the link on WhatsApp ourselves
    reminder_enable: false,
    notes: { invoice_id: i.invoiceId },
    ...(i.callbackUrl ? { callback_url: i.callbackUrl, callback_method: "get" } : {}),
    ...(i.expireBy ? { expire_by: Math.floor(i.expireBy.getTime() / 1000) } : {}),
  };
}

export async function createPaymentLink(
  body: Record<string, unknown>,
  keyId: string,
  keySecret: string,
  fetchFn: typeof fetch = fetch,
): Promise<{ id: string; short_url: string; status: string }> {
  const res = await fetchFn("https://api.razorpay.com/v1/payment_links", {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Basic ${btoa(`${keyId}:${keySecret}`)}` },
    body: JSON.stringify(body),
  });
  const json = await res.json();
  if (!res.ok) throw new Error(`Razorpay: ${json?.error?.description ?? res.status}`);
  return json;
}

/** Razorpay signs the raw request body with the webhook secret (HMAC-SHA256, hex). */
export async function verifyWebhookSignature(rawBody: string, signature: string | null, secret: string): Promise<boolean> {
  if (!signature) return false;
  return timingSafeEqual(await hmacSha256Hex(secret, rawBody), signature);
}

export type LinkEvent =
  | { kind: "paid"; paymentLinkId: string; paymentId: string; amountPaise: number; method: string | null }
  | { kind: "closed"; paymentLinkId: string; status: string }
  | { kind: "ignored"; event: string };

/** The parts of a webhook we act on. */
export function parseWebhook(payload: any): LinkEvent {
  const event: string = payload?.event ?? "";
  const link = payload?.payload?.payment_link?.entity;
  if (event === "payment_link.paid" && link) {
    const pay = payload?.payload?.payment?.entity;
    return {
      kind: "paid",
      paymentLinkId: link.id,
      paymentId: pay?.id ?? "",
      amountPaise: pay?.amount ?? link.amount_paid ?? link.amount,
      method: pay?.method ?? null,
    };
  }
  if ((event === "payment_link.expired" || event === "payment_link.cancelled") && link) {
    return { kind: "closed", paymentLinkId: link.id, status: link.status };
  }
  return { kind: "ignored", event };
}

/** Cancels an unpaid link. Razorpay refuses once it is paid, so a late payment is never lost. */
export async function cancelPaymentLink(
  linkId: string,
  keyId: string,
  keySecret: string,
  fetchFn: typeof fetch = fetch,
): Promise<{ status: string }> {
  const res = await fetchFn(`https://api.razorpay.com/v1/payment_links/${encodeURIComponent(linkId)}/cancel`, {
    method: "POST",
    headers: { authorization: `Basic ${btoa(`${keyId}:${keySecret}`)}` },
  });
  const json = await res.json();
  if (!res.ok) throw new Error(`Razorpay: ${json?.error?.description ?? res.status}`);
  return json;
}
