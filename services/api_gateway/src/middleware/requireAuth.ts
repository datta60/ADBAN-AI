import type { NextFunction, Request, Response } from 'express';
import { UnauthorizedError } from '../core/errors';
import type { TokenService } from '../modules/auth/token.service';

export function createRequireAuth(tokenService: TokenService) {
  return (req: Request, _res: Response, next: NextFunction): void => {
    const authHeader = req.header('authorization');
    if (!authHeader) {
      next(new UnauthorizedError('AUTH_MISSING_TOKEN', 'Authorization header is required.'));
      return;
    }

    const [scheme, token] = authHeader.split(' ');
    if (scheme?.toLowerCase() !== 'bearer' || !token) {
      next(new UnauthorizedError('AUTH_INVALID_HEADER', 'Authorization must use Bearer token.'));
      return;
    }

    try {
      const payload = tokenService.verifyAccessToken(token);
      req.user = {
        id: payload.sub,
        email: payload.email,
        role: payload.role,
      };
      next();
    } catch (error) {
      next(error);
    }
  };
}
