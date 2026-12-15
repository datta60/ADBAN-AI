import { randomBytes, timingSafeEqual } from 'node:crypto';
import { Router, type Request, type Response } from 'express';
import type { AppEnv } from '../../config/env';
import { ForbiddenError, UnauthorizedError } from '../../core/errors';
import { createRateLimiter } from '../../middleware/rateLimit';
import { createRequireAuth } from '../../middleware/requireAuth';
import { LoginSchema, LogoutSchema, RefreshSchema, RegisterSchema } from './auth.schema';
import type { AuthService, AuthSessionResult } from './auth.service';
import { parseDurationMs, type TokenService } from './token.service';

const REFRESH_COOKIE_NAME = 'adban_refresh_token';

function isWebClient(req: Request): boolean {
  return (
    req.header('x-client-platform')?.toLowerCase() === 'web' ||
    Boolean(req.cookies?.[REFRESH_COOKIE_NAME])
  );
}

function safeEqual(a: string, b: string): boolean {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}

function assertWebCsrf(req: Request, env: AppEnv): void {
  const cookieCsrf = req.cookies?.[env.CSRF_COOKIE_NAME];
  const headerCsrf = req.header('x-csrf-token');
  if (
    typeof cookieCsrf !== 'string' ||
    typeof headerCsrf !== 'string' ||
    cookieCsrf.length === 0 ||
    !safeEqual(cookieCsrf, headerCsrf)
  ) {
    throw new ForbiddenError(
      'CSRF_TOKEN_INVALID',
      'Missing or invalid CSRF token for cookie-authenticated web request.',
    );
  }
}

function attachWebCookies(
  res: Response,
  env: AppEnv,
  refreshToken: string,
): string {
  const maxAge = parseDurationMs(env.JWT_REFRESH_TTL);
  const csrfToken = randomBytes(24).toString('hex');

  res.cookie(REFRESH_COOKIE_NAME, refreshToken, {
    httpOnly: true,
    secure: env.COOKIE_SECURE,
    sameSite: 'lax',
    path: `/api/${env.API_VERSION}/auth`,
    maxAge,
  });

  res.cookie(env.CSRF_COOKIE_NAME, csrfToken, {
    httpOnly: false,
    secure: env.COOKIE_SECURE,
    sameSite: 'lax',
    path: '/',
    maxAge,
  });

  return csrfToken;
}

function clearWebCookies(res: Response, env: AppEnv): void {
  res.clearCookie(REFRESH_COOKIE_NAME, {
    httpOnly: true,
    secure: env.COOKIE_SECURE,
    sameSite: 'lax',
    path: `/api/${env.API_VERSION}/auth`,
  });
  res.clearCookie(env.CSRF_COOKIE_NAME, {
    httpOnly: false,
    secure: env.COOKIE_SECURE,
    sameSite: 'lax',
    path: '/',
  });
}

function formatAuthResponse(
  req: Request,
  res: Response,
  env: AppEnv,
  result: AuthSessionResult,
) {
  if (isWebClient(req)) {
    const csrfToken = attachWebCookies(res, env, result.refreshToken);
    return {
      user: result.user,
      accessToken: result.accessToken,
      csrfToken,
    };
  }
  return {
    user: result.user,
    accessToken: result.accessToken,
    refreshToken: result.refreshToken,
  };
}

export function createAuthRouter(
  env: AppEnv,
  authService: AuthService,
  tokenService: TokenService,
): Router {
  const router = Router();
  const requireAuth = createRequireAuth(tokenService);
  const authRateLimit = createRateLimiter({
    windowMs: 60_000,
    maxRequests: env.NODE_ENV === 'test' ? 200 : 20,
  });

  router.post('/register', authRateLimit, async (req, res, next) => {
    try {
      const input = RegisterSchema.parse(req.body);
      const result = await authService.register(input);
      res.status(201).json({
        success: true,
        data: formatAuthResponse(req, res, env, result),
      });
    } catch (error) {
      next(error);
    }
  });

  router.post('/login', authRateLimit, async (req, res, next) => {
    try {
      const input = LoginSchema.parse(req.body);
      const result = await authService.login(input);
      res.status(200).json({
        success: true,
        data: formatAuthResponse(req, res, env, result),
      });
    } catch (error) {
      next(error);
    }
  });

  router.post('/refresh', authRateLimit, async (req, res, next) => {
    try {
      const body = RefreshSchema.parse(req.body ?? {});
      const cookieToken = req.cookies?.[REFRESH_COOKIE_NAME];
      const usingCookie = typeof cookieToken === 'string' && cookieToken.length > 0;

      if (usingCookie || req.header('x-client-platform')?.toLowerCase() === 'web') {
        assertWebCsrf(req, env);
      }

      const rawToken = usingCookie ? cookieToken : body.refreshToken;
      if (!rawToken) {
        throw new UnauthorizedError(
          'AUTH_MISSING_REFRESH_TOKEN',
          'Refresh token is required.',
        );
      }

      const result = await authService.refresh(rawToken);
      res.status(200).json({
        success: true,
        data: formatAuthResponse(req, res, env, result),
      });
    } catch (error) {
      next(error);
    }
  });

  router.post('/logout', async (req, res, next) => {
    try {
      const body = LogoutSchema.parse(req.body ?? {});
      const cookieToken = req.cookies?.[REFRESH_COOKIE_NAME];
      const usingCookie = typeof cookieToken === 'string' && cookieToken.length > 0;

      if (usingCookie) {
        assertWebCsrf(req, env);
      }

      const rawToken = usingCookie ? cookieToken : body.refreshToken;
      await authService.logout(rawToken);
      clearWebCookies(res, env);

      res.status(200).json({
        success: true,
        data: { loggedOut: true },
      });
    } catch (error) {
      next(error);
    }
  });

  router.post('/logout-all', requireAuth, async (req, res, next) => {
    try {
      if (req.cookies?.[REFRESH_COOKIE_NAME]) {
        assertWebCsrf(req, env);
      }
      const revokedCount = await authService.logoutAll(req.user!.id);
      clearWebCookies(res, env);
      res.status(200).json({
        success: true,
        data: { revokedSessions: revokedCount },
      });
    } catch (error) {
      next(error);
    }
  });

  router.get('/sessions', requireAuth, async (req, res, next) => {
    try {
      const sessions = await authService.listSessions(req.user!.id);
      res.status(200).json({
        success: true,
        data: { sessions },
      });
    } catch (error) {
      next(error);
    }
  });

  return router;
}
