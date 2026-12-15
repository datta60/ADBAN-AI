import type { NextFunction, Request, Response } from 'express';
import { ZodError } from 'zod';
import type { Logger } from '../config/logger';

export class AppError extends Error {
  public readonly statusCode: number;
  public readonly code: string;
  public readonly details?: unknown;

  constructor(statusCode: number, code: string, message: string, details?: unknown) {
    super(message);
    this.name = 'AppError';
    this.statusCode = statusCode;
    this.code = code;
    this.details = details;
  }
}

export class UnsupportedLanguageError extends AppError {
  constructor(requested: string) {
    super(
      400,
      'UNSUPPORTED_LANGUAGE',
      `Language "${requested}" is not supported. ADBAN AI supports only: en, bn, hi.`,
      { supportedLanguages: ['en', 'bn', 'hi'], requested },
    );
  }
}

export class NotImplementedPhaseError extends AppError {
  constructor(moduleName: string, targetPhase: number) {
    super(
      501,
      'PHASE_NOT_ENABLED',
      `Module "${moduleName}" is scheduled for Phase ${targetPhase} and is not active in Phase 1.`,
      { module: moduleName, targetPhase },
    );
  }
}

export class UnauthorizedError extends AppError {
  constructor(code = 'AUTH_UNAUTHORIZED', message = 'Authentication required.') {
    super(401, code, message);
  }
}

export class ForbiddenError extends AppError {
  constructor(code = 'AUTH_FORBIDDEN', message = 'Access denied.') {
    super(403, code, message);
  }
}

export class ConflictError extends AppError {
  constructor(code = 'RESOURCE_CONFLICT', message = 'Resource already exists.') {
    super(409, code, message);
  }
}

export class TooManyRequestsError extends AppError {
  constructor(message = 'Too many requests. Please try again shortly.') {
    super(429, 'RATE_LIMIT_EXCEEDED', message);
  }
}

export class ServiceUnavailableError extends AppError {
  constructor(message = 'Database service is not connected.') {
    super(503, 'DATABASE_UNAVAILABLE', message);
  }
}

export class NotFoundError extends AppError {
  constructor(code = 'RESOURCE_NOT_FOUND', message = 'Resource not found.') {
    super(404, code, message);
  }
}

export class BadRequestError extends AppError {
  constructor(code = 'BAD_REQUEST', message = 'Invalid request.', details?: unknown) {
    super(400, code, message, details);
  }
}

export function notFoundHandler(req: Request, _res: Response, next: NextFunction): void {
  next(
    new AppError(404, 'ROUTE_NOT_FOUND', `No endpoint matches ${req.method} ${req.originalUrl}.`),
  );
}

export function createErrorHandler(logger: Logger) {
  return (err: unknown, req: Request, res: Response, _next: NextFunction): void => {
    const requestId = req.requestId ?? 'unknown';

    if (err instanceof AppError) {
      if (err.statusCode >= 500) {
        logger.error(err.message, { requestId, code: err.code, path: req.originalUrl });
      }
      res.status(err.statusCode).json({
        success: false,
        error: {
          code: err.code,
          message: err.message,
          requestId,
          ...(err.details !== undefined ? { details: err.details } : {}),
        },
      });
      return;
    }

    if (err instanceof ZodError) {
      res.status(400).json({
        success: false,
        error: {
          code: 'VALIDATION_ERROR',
          message: 'Request validation failed.',
          requestId,
          details: err.flatten(),
        },
      });
      return;
    }

    const message = err instanceof Error ? err.message : 'Unexpected server error';
    logger.error('Unhandled server error', { requestId, message, path: req.originalUrl });

    res.status(500).json({
      success: false,
      error: {
        code: 'INTERNAL_SERVER_ERROR',
        message: 'An unexpected internal error occurred.',
        requestId,
      },
    });
  };
}
