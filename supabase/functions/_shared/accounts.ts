// Each clinic's own WhatsApp, SMS and Razorpay accounts. An owner enters them in
// the app (Settings → Accounts); the keys are kept in Supabase Vault and read
// here through clinic_account_keys, which only the service key may call.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

export type Provider = "whatsapp" | "sms" | "razorpay";

export interface WhatsAppAccount {
  phoneNumberId: string;
  token: string;
  appSecret: string;
  verifyToken: string;
  otpTemplate: string;
  /** Languages Meta has approved the code template in. */
  otpLanguages: string[];
}

export interface SmsAccount {
  authKey: string;
  otpTemplateId?: string;
}

export interface RazorpayAccount {
  keyId: string;
  keySecret: string;
  webhookSecret: string;
}

/** The clinic has not entered this account. Never worth retrying. */
export class NoAccountError extends Error {
  readonly provider: Provider;
  constructor(provider: Provider) {
    super(`This clinic has not added its ${provider} account`);
    this.provider = provider;
  }
}

type Raw = { settings?: Record<string, unknown>; keys?: Record<string, unknown> } | null | undefined;

const text = (v: unknown): string => (typeof v === "string" ? v.trim() : "");

export function whatsAppAccount(raw: Raw): WhatsAppAccount | null {
  const s = raw?.settings ?? {}, k = raw?.keys ?? {};
  const account = {
    phoneNumberId: text(s.phone_number_id),
    token: text(k.token),
    appSecret: text(k.app_secret),
    verifyToken: text(s.verify_token),
    otpTemplate: text(s.otp_template) || "dantara_otp",
    otpLanguages: Array.isArray(s.otp_languages) ? s.otp_languages.map(text).filter(Boolean) : ["en"],
  };
  return account.phoneNumberId && account.token && account.appSecret ? account : null;
}

export function smsAccount(raw: Raw): SmsAccount | null {
  const authKey = text(raw?.keys?.auth_key);
  if (!authKey) return null;
  const otpTemplateId = text(raw?.settings?.otp_template_id);
  return otpTemplateId ? { authKey, otpTemplateId } : { authKey };
}

export function razorpayAccount(raw: Raw): RazorpayAccount | null {
  const account = {
    keyId: text(raw?.settings?.key_id),
    keySecret: text(raw?.keys?.key_secret),
    webhookSecret: text(raw?.keys?.webhook_secret),
  };
  return account.keyId && account.keySecret && account.webhookSecret ? account : null;
}

const parsers = { whatsapp: whatsAppAccount, sms: smsAccount, razorpay: razorpayAccount };
type AccountOf<P extends Provider> = NonNullable<ReturnType<(typeof parsers)[P]>>;

/** The clinic's account, or null when it has none. [db] must be the service client. */
export async function findAccount<P extends Provider>(db: SupabaseClient, orgId: string, provider: P): Promise<AccountOf<P> | null> {
  const { data, error } = await db.rpc("clinic_account_keys", { p_org: orgId, p_provider: provider });
  if (error) throw error;
  return parsers[provider](data as Raw) as AccountOf<P> | null;
}

/** Like [findAccount], but a clinic without the account is an error. */
export async function account<P extends Provider>(db: SupabaseClient, orgId: string, provider: P): Promise<AccountOf<P>> {
  const found = await findAccount(db, orgId, provider);
  if (!found) throw new NoAccountError(provider);
  return found;
}

/** Remembers each clinic's accounts for one run of the message queue. */
export function accountCache(db: SupabaseClient) {
  const seen = new Map<string, Promise<unknown>>();
  return <P extends Provider>(orgId: string, provider: P): Promise<AccountOf<P>> => {
    const key = `${orgId}/${provider}`;
    if (!seen.has(key)) seen.set(key, account(db, orgId, provider));
    return seen.get(key) as Promise<AccountOf<P>>;
  };
}

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * The clinic a webhook is for, from the last part of its address:
 * .../functions/v1/payment-webhook/<clinic id>. Each clinic's Meta app and
 * Razorpay account is given its own address in Settings → Accounts.
 */
export function clinicFromUrl(url: string): string | null {
  const last = new URL(url).pathname.replace(/\/+$/, "").split("/").pop() ?? "";
  return uuid.test(last) ? last.toLowerCase() : null;
}
