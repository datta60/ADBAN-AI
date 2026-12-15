import type { NextFunction, Request, Response } from 'express';
import { SUPPORTED_LANGUAGES, type SupportedLanguage } from '../core/constants';
import { UnsupportedLanguageError } from '../core/errors';

const SUPPORTED_SET = new Set<string>(SUPPORTED_LANGUAGES);

function normalizeLocaleToken(raw: string): string {
  const base = raw.trim().toLowerCase().split(/[-_]/)[0];
  return base ?? '';
}

/**
 * Enforces ADBAN AI's strict 3-language boundary (en, bn, hi).
 * - Explicit `?lang=` or `x-adban-lang` values outside {en, bn, hi} return HTTP 400.
 * - Standard `Accept-Language` falls back to `defaultLanguage` if none of the client's
 *   browser preferences match {en, bn, hi}.
 */
export function createLanguageGuard(defaultLanguage: SupportedLanguage) {
  return (req: Request, _res: Response, next: NextFunction): void => {
    const queryLang = typeof req.query.lang === 'string' ? req.query.lang : undefined;
    const headerLang = req.header('x-adban-lang');
    const explicit = queryLang ?? headerLang;

    if (explicit !== undefined && explicit.trim().length > 0) {
      const normalized = normalizeLocaleToken(explicit);
      if (!SUPPORTED_SET.has(normalized)) {
        next(new UnsupportedLanguageError(explicit.trim()));
        return;
      }
      req.language = normalized as SupportedLanguage;
      next();
      return;
    }

    const acceptLanguage = req.header('accept-language');
    if (acceptLanguage) {
      const candidates = acceptLanguage.split(',').map((part) => {
        const tag = part.split(';')[0] ?? '';
        return normalizeLocaleToken(tag);
      });
      const matched = candidates.find((code) => SUPPORTED_SET.has(code));
      if (matched) {
        req.language = matched as SupportedLanguage;
        next();
        return;
      }
    }

    req.language = defaultLanguage;
    next();
  };
}
