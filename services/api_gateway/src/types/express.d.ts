import type { SupportedLanguage } from '../core/constants';

declare global {
  namespace Express {
    interface Request {
      requestId: string;
      language: SupportedLanguage;
    }
  }
}

export {};
