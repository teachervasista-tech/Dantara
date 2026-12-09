// Consent wording shown on patient links. Must match
// apps/clinic/lib/data/consent_texts.dart word for word; a shared fixture
// (fixtures/consent_hashes.json) is checked by both test suites.
import { sha256Hex } from "./crypto.ts";

export const consentTexts: Record<string, string> = {
  "treatment_plan/v1":
    "The dentist has explained my diagnosis, the treatment I have accepted, the alternatives (including no " +
    "treatment), the expected benefits and risks, and the estimated cost. I understand the estimate may change " +
    "if the treatment needs to change, and that I will be told before any change. I agree to the treatment above.",
};

export function consentText(purpose: string, version: string): string {
  const text = consentTexts[`${purpose}/${version}`];
  if (!text) throw new Error(`No consent text for ${purpose} ${version}`);
  return text;
}

export function consentSha256(purpose: string, version: string): Promise<string> {
  return sha256Hex(consentText(purpose, version));
}
