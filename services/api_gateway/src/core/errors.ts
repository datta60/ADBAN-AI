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
