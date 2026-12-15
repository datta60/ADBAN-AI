import type { SupportedLanguage } from '../core/constants';

export interface AuthenticatedUser {
  id: string;
  email: string;
  role: 'user';
}

declare global {
  namespace Express {
    interface Request {
      requestId: string;
      language: SupportedLanguage;
      user?: AuthenticatedUser;
    }
  }
}

export {};
