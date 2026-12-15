export const BRAND = {
  name: 'ADBAN AI',
  meaning: 'Arnob Datta · Bangladesh',
  tagline: 'Your Personal Intelligence',
  origin: 'Bangladesh',
} as const;

export const SUPPORTED_LANGUAGES = ['en', 'bn', 'hi'] as const;
export type SupportedLanguage = (typeof SUPPORTED_LANGUAGES)[number];

export const API_VERSION = 'v1' as const;
export const CURRENT_PHASE = 1 as const;
