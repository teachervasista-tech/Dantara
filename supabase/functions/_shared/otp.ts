// One-time codes that unlock clinical content behind a patient link.
import { sha256Hex, timingSafeEqual } from "./crypto.ts";

export const OTP_MINUTES = 10;
export const OTP_MAX_ATTEMPTS = 5;
export const OTP_RESEND_SECONDS = 60;

export type OtpResult = "ok" | "expired" | "wrong" | "locked" | "none";

/** Hash bound to the token so a code cannot be reused on another link. */
export function otpHash(tokenSha256: string, code: string): Promise<string> {
  return sha256Hex(`${tokenSha256}:${code.trim()}`);
}

export async function checkOtp(
  row: { otp_sha256: string | null; otp_expires_at: string | null; otp_attempts: number },
  tokenSha256: string,
  code: string,
  now: Date,
): Promise<OtpResult> {
  if (!row.otp_sha256 || !row.otp_expires_at) return "none";
  if (row.otp_attempts >= OTP_MAX_ATTEMPTS) return "locked";
  if (new Date(row.otp_expires_at) < now) return "expired";
  return timingSafeEqual(await otpHash(tokenSha256, code), row.otp_sha256) ? "ok" : "wrong";
}

/** Whether a new code may be sent now (one per minute). */
export function canResend(row: { otp_expires_at: string | null }, now: Date): boolean {
  if (!row.otp_expires_at) return true;
  const sentAt = new Date(row.otp_expires_at).getTime() - OTP_MINUTES * 60_000;
  return now.getTime() - sentAt >= OTP_RESEND_SECONDS * 1000;
}
