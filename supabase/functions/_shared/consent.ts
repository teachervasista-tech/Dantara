// Consent wording shown on patient links. Must match
// apps/clinic/lib/data/consent_texts.dart word for word; a shared fixture
// (fixtures/consent_hashes.json) is checked by both test suites.
import { sha256Hex } from "./crypto.ts";

export const consentTexts: Record<string, string> = {
  "treatment_plan/v1":
    "The dentist has explained my diagnosis, the treatment I have accepted, the alternatives (including no " +
    "treatment), the expected benefits and risks, and the estimated cost. I understand the estimate may change " +
    "if the treatment needs to change, and that I will be told before any change. I agree to the treatment above.",
  // Draft: see approvedConsentLanguages.
  "treatment_plan/v1-te":
    "డెంటిస్ట్ నా సమస్య ఏమిటో, నేను ఒప్పుకున్న చికిత్స ఏమిటో, ఇతర మార్గాలు ఏమిటో (చికిత్స చేయించుకోకపోవడంతో సహా), " +
    "ఆశించే ప్రయోజనాలు, రిస్క్‌లు, అంచనా ఖర్చు గురించి నాకు వివరించారు. చికిత్సను మార్చాల్సి వస్తే అంచనా ఖర్చు కూడా మారవచ్చని, " +
    "ఏ మార్పు చేసినా ముందుగా నాకు చెప్తారని నాకు అర్థమైంది. పైన ఉన్న చికిత్సకు నేను అంగీకరిస్తున్నాను.",
};

/**
 * Languages whose consent wording the clinic has read and approved. Patients
 * are shown, and can agree to, only English until a language is listed here.
 * Change it together with ConsentTexts.approvedLanguages in the clinic app.
 */
export const approvedConsentLanguages: string[] = [];

/** Approved translations of a consent, for the patient page to choose from. */
export function consentTranslations(
  purpose: string,
  version: string,
  approved: string[] = approvedConsentLanguages,
): Record<string, { version: string; text: string }> {
  return Object.fromEntries(
    approved.filter((l) => consentTexts[`${purpose}/${version}-${l}`])
      .map((l) => [l, { version: `${version}-${l}`, text: consentText(purpose, `${version}-${l}`) }]),
  );
}

/** The version the patient agreed to, or null when they cannot have been shown it. */
export function shownConsentVersion(
  purpose: string,
  version: string,
  claimed: unknown,
  approved: string[] = approvedConsentLanguages,
): string | null {
  if (claimed === undefined || claimed === null || claimed === version) return version;
  return Object.values(consentTranslations(purpose, version, approved)).some((t) => t.version === claimed) ? String(claimed) : null;
}

export function consentText(purpose: string, version: string): string {
  const text = consentTexts[`${purpose}/${version}`];
  if (!text) throw new Error(`No consent text for ${purpose} ${version}`);
  return text;
}

export function consentSha256(purpose: string, version: string): Promise<string> {
  return sha256Hex(consentText(purpose, version));
}
