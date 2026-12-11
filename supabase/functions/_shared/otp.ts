// One-time codes that unlock clinical content behind a patient link. The
// database counts codes and tries (start_link_code, check_link_code), so that
// tries sent at the same moment cannot slip past the limits.
import { sha256Hex } from "./crypto.ts";

export type CodeStart = "ok" | "wait" | "limit";
export type CodeResult = "ok" | "wrong" | "expired" | "locked" | "limit" | "none";

const tooMany = "Too many codes or tries today. Please try again tomorrow, or call the clinic.";

/** What the patient reads when a code is not sent or not accepted. */
export const codeStartMessages: Record<Exclude<CodeStart, "ok">, string> = {
  wait: "Please wait a minute before asking for another code",
  limit: tooMany,
};
export const codeMessages: Record<Exclude<CodeResult, "ok">, string> = {
  wrong: "That code is not right. Please check and try again.",
  expired: "That code has expired. Ask for a new one.",
  locked: "Too many tries. Ask for a new code.",
  limit: tooMany,
  none: "Ask for a code first.",
};

/** Hash bound to the token so a code cannot be reused on another link. */
export function otpHash(tokenSha256: string, code: string): Promise<string> {
  return sha256Hex(`${tokenSha256}:${code.trim()}`);
}
