import type { SupportedLanguage } from '../../core/constants';

const SECRET_PATTERNS: RegExp[] = [
  // OpenAI / Anthropic / GitHub / Google / generic prefixed keys
  /\bsk-(?:proj-|live-|test-)?[A-Za-z0-9_-]{16,}\b/i,
  /\bgh[pousr]_[A-Za-z0-9]{20,}\b/,
  /\bAIza[0-9A-Za-z_-]{25,}\b/,
  /\bAKIA[0-9A-Z]{16}\b/,
  // JWT tokens (3 base64url segments starting with eyJ)
  /\beyJ[A-Za-z0-9_-]{6,}\.eyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_-]{6,}\b/,
  // PEM private keys
  /-----BEGIN [A-Z ]*PRIVATE KEY-----/i,
  // Bearer tokens or DB connection strings with credentials
  /\bBearer\s+[A-Za-z0-9._-]{16,}\b/i,
  /\bmongodb(?:\+srv)?:\/\/[^:\s]+:[^@\s]+@/i,
  // Explicit password / credential / API key / token / OTP statements (en, bn, hi)
  /\b(?:password|passcode|passphrase|pwd|pin\s*code|secret\s*key|api\s*key|access\s*token|refresh\s*token|auth\s*token)\b\s*(?:is|=|:|হলো|হল|है)?\s*\S+/i,
  /\b(?:otp|one[- ]time[- ]password|verification\s*code)\b\s*(?:is|=|:|হলো|হল|है)?\s*\d{4,8}\b/i,
  /(?:পাসওয়ার্ড|পিন|ওটিপি|সিক্রেট\s*কি|এপিআই\s*কি|টোকেন)\s*(?:হলো|হল|হচ্ছে|:|=)?\s*\S+/u,
  /(?:पासवर्ड|पिन|ओटीपी|सीक्रेट\s*की|एपीआई\s*की|टोकन)\s*(?:है|:|=)?\s*\S+/u,
];

const SENSITIVE_PII_PATTERNS: RegExp[] = [
  // Payment cards / bank accounts / mobile financial services (bKash, Nagad, Rocket)
  /\b(?:\d[ -]*?){13,19}\b/,
  /\b(?:bank\s*account|account\s*number|routing\s*number|iban|swift|cvv|bkash|nagad|rocket\s*number)\b/i,
  /(?:ব্যাংক\s*অ্যাকাউন্ট|বিকাশ|নগদ|রকেট\s*নম্বর|কার্ড\s*নম্বর)/u,
  /(?:बैंक\s*खाता|खाता\s*नंबर|कार्ड\s*नंबर)/u,
  // Government IDs & passports
  /\b(?:nid|national\s*id|passport\s*(?:number|no)?|ssn|social\s*security|aadhaar|pan\s*card|driving\s*licen[sc]e)\b/i,
  /(?:জাতীয়\s*পরিচয়পত্র|পাসপোর্ট|এনআইডি)/u,
  /(?:आधार|पासपोर्ट|पैन\s*कार्ड)/u,
  // Medical & health info
  /\b(?:medical\s*record|diagnosis|diagnosed\s*with|blood\s*group|prescription|medication|diabetes|hypertension|allergy)\b/i,
  /(?:রক্তের\s*গ্রুপ|ডায়াবেটিস|ওষুধ|রোগ|চিকিৎসা)/u,
  /(?:ब्लड\s*ग्रुप|डायबिटीज|दवा|बीमारी)/u,
  // Exact home address
  /\b(?:home\s*address|street\s*address|house\s*no|flat\s*no|apartment\s*no|zip\s*code|postal\s*code)\b/i,
  /(?:বাসার\s*ঠিকানা|বাড়ি\s*নং|ফ্ল্যাট\s*নং)/u,
  /(?:घर\s*का\s*पता|मकान\s*नंबर|फ्लैट\s*नंबर)/u,
];

/**
 * Returns true if the text contains passwords, API keys, JWTs, OTPs,
 * private keys, or other authentication credentials that must NEVER be stored.
 */
export function containsSecretOrCredential(text: string): boolean {
  if (!text || !text.trim()) return false;
  return SECRET_PATTERNS.some((pattern) => pattern.test(text));
}

/**
 * Conservatively detects sensitive personal information (financial, IDs,
 * health, exact home address) that must require explicit user consent.
 */
export function isSensitivePersonalInfo(text: string): boolean {
  if (!text || !text.trim()) return false;
  return SENSITIVE_PII_PATTERNS.some((pattern) => pattern.test(text));
}

const STOP_WORDS = new Set([
  'i',
  'me',
  'my',
  'mine',
  'am',
  'is',
  'are',
  'was',
  'were',
  'the',
  'a',
  'an',
  'and',
  'or',
  'to',
  'of',
  'in',
  'on',
  'at',
  'for',
  'with',
  'that',
  'this',
  'it',
  'ami',
  'amar',
  'eta',
  'আমি',
  'আমার',
  'এটা',
  'এবং',
  'मैं',
  'मेरा',
  'मेरी',
  'और',
  'है',
  'हूँ',
]);

/**
 * Unicode-aware tokenizer supporting English, Bangla (\u0980-\u09FF),
 * Banglish, and Hindi (\u0900-\u097F).
 */
export function tokenizeMultilingual(
  text: string,
  _language?: SupportedLanguage,
): string[] {
  const matches = text
    .toLowerCase()
    .match(/[\p{L}\p{M}\p{N}_-]+/gu);
  if (!matches) return [];

  const unique = new Set<string>();
  for (const token of matches) {
    const cleaned = token.replace(/^[-_]+|[-_]+$/g, '');
    if (cleaned.length < 2) continue;
    if (STOP_WORDS.has(cleaned)) continue;
    unique.add(cleaned);
  }
  return Array.from(unique).slice(0, 24);
}
