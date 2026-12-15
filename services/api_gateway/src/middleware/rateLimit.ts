import type { NextFunction, Request, Response } from 'express';
import { TooManyRequestsError } from '../core/errors';

interface RateBucket {
  count: number;
  resetAt: number;
}

export interface RateLimitOptions {
  windowMs: number;
  maxRequests: number;
  keyBy?: 'ip' | 'user';
}

/**
 * In-memory sliding-window rate limiter (Redis optional/deferred in Phases 1–10).
 */
export function createRateLimiter(options: RateLimitOptions) {
  const buckets = new Map<string, RateBucket>();

  return (req: Request, res: Response, next: NextFunction): void => {
    const now = Date.now();
    if (buckets.size > 1000) {
      for (const [k, bucket] of buckets.entries()) {
        if (bucket.resetAt <= now) {
          buckets.delete(k);
        }
      }
    }

    const identity =
      options.keyBy === 'user' && req.user?.id
        ? `user:${req.user.id}`
        : `ip:${req.ip ?? 'unknown'}`;
    const key = `${identity}:${req.baseUrl}${req.path}`;
    const current = buckets.get(key);

    if (!current || current.resetAt <= now) {
      buckets.set(key, { count: 1, resetAt: now + options.windowMs });
      res.setHeader('X-RateLimit-Limit', String(options.maxRequests));
      res.setHeader('X-RateLimit-Remaining', String(options.maxRequests - 1));
      next();
      return;
    }

    if (current.count >= options.maxRequests) {
      const retryAfterSec = Math.max(1, Math.ceil((current.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfterSec));
      next(new TooManyRequestsError());
      return;
    }

    current.count += 1;
    res.setHeader('X-RateLimit-Limit', String(options.maxRequests));
    res.setHeader('X-RateLimit-Remaining', String(options.maxRequests - current.count));
    next();
  };
}
