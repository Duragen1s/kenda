import { tooManyRequests } from '../lib/errors.js';

const DEFAULT_MAX_KEYS = 5000;
const DEFAULT_CLEANUP_INTERVAL_MS = 60_000;

function evictOverflow(map, maxKeys) {
  while (map.size >= maxKeys) {
    const oldestKey = map.keys().next().value;
    if (oldestKey === undefined) break;
    map.delete(oldestKey);
  }
}

function getClientIp(req) {
  return req.ip || req.socket?.remoteAddress || 'unknown';
}

function createPeriodicCleanup(callback, intervalMs = DEFAULT_CLEANUP_INTERVAL_MS) {
  const timer = setInterval(callback, intervalMs);
  if (typeof timer.unref === 'function') {
    timer.unref();
  }
  return timer;
}

/**
 * Lightweight in-memory OTP rate limiter enforcing per-target cooldown and rolling window cap.
 * Uses a bounded Map with oldest-entry eviction and periodic unref'd cleanup.
 */
export function createOtpRateLimiter({
  cooldownMs = 30_000,
  windowMs = 15 * 60_000,
  maxPerWindow = 5,
  maxKeys = DEFAULT_MAX_KEYS,
  cleanupIntervalMs = DEFAULT_CLEANUP_INTERVAL_MS,
  enabled = true,
} = {}) {
  const buckets = new Map();

  function prune(nowMs = Date.now()) {
    for (const [key, entry] of buckets.entries()) {
      const fresh = entry.timestamps.filter((ts) => nowMs - ts < windowMs);
      if (fresh.length === 0) {
        buckets.delete(key);
      } else {
        entry.timestamps = fresh;
      }
    }
  }

  const timer = createPeriodicCleanup(() => prune(), cleanupIntervalMs);

  return {
    checkAndRecord(key) {
      if (!enabled) {
        return { allowed: true, retryAfterSeconds: 0 };
      }

      const nowMs = Date.now();
      const existing = buckets.get(key);
      if (!existing) {
        if (buckets.size >= maxKeys) {
          prune(nowMs);
          evictOverflow(buckets, maxKeys);
        }
      }

      const entry = existing ?? { timestamps: [] };
      entry.timestamps = entry.timestamps.filter((ts) => nowMs - ts < windowMs);

      const lastTs = entry.timestamps[entry.timestamps.length - 1];
      if (lastTs !== undefined && nowMs - lastTs < cooldownMs) {
        const retryAfterSeconds = Math.max(1, Math.ceil((cooldownMs - (nowMs - lastTs)) / 1000));
        return {
          allowed: false,
          retryAfterSeconds,
          reason: 'cooldown',
        };
      }

      if (entry.timestamps.length >= maxPerWindow) {
        const oldestTs = entry.timestamps[0];
        const retryAfterSeconds = Math.max(1, Math.ceil((windowMs - (nowMs - oldestTs)) / 1000));
        return {
          allowed: false,
          retryAfterSeconds,
          reason: 'window',
        };
      }

      entry.timestamps.push(nowMs);
      // Refresh insertion order so eviction targets oldest-used key
      buckets.delete(key);
      buckets.set(key, entry);
      return { allowed: true, retryAfterSeconds: 0 };
    },
    middleware(keyFn) {
      return (req, _res, next) => {
        const key = keyFn(req);
        if (!key) return next();
        const result = this.checkAndRecord(key);
        if (!result.allowed) {
          return next(
            tooManyRequests('RATE_LIMITED', 'too many requests, please wait a moment', {
              retryAfterSeconds: result.retryAfterSeconds,
            }),
          );
        }
        return next();
      };
    },
    reset() {
      buckets.clear();
    },
    stop() {
      clearInterval(timer);
    },
  };
}

/**
 * Bounded rolling-window rate limiter returning reusable Express middleware.
 */
export function createWindowRateLimiter({
  windowMs = 60_000,
  max = 30,
  maxKeys = DEFAULT_MAX_KEYS,
  cleanupIntervalMs = DEFAULT_CLEANUP_INTERVAL_MS,
  enabled = true,
} = {}) {
  const buckets = new Map();

  function prune(nowMs = Date.now()) {
    for (const [key, entry] of buckets.entries()) {
      if (nowMs - entry.windowStart >= windowMs) {
        buckets.delete(key);
      }
    }
  }

  const timer = createPeriodicCleanup(() => prune(), cleanupIntervalMs);

  return {
    checkAndRecord(key) {
      if (!enabled) {
        return { allowed: true, retryAfterSeconds: 0 };
      }

      const nowMs = Date.now();
      let entry = buckets.get(key);
      if (!entry || nowMs - entry.windowStart >= windowMs) {
        if (!entry && buckets.size >= maxKeys) {
          prune(nowMs);
          evictOverflow(buckets, maxKeys);
        }
        entry = { windowStart: nowMs, count: 0 };
      }

      if (entry.count >= max) {
        const retryAfterSeconds = Math.max(
          1,
          Math.ceil((windowMs - (nowMs - entry.windowStart)) / 1000),
        );
        return { allowed: false, retryAfterSeconds };
      }

      entry.count += 1;
      buckets.delete(key);
      buckets.set(key, entry);
      return { allowed: true, retryAfterSeconds: 0 };
    },
    middleware(keyFn, { code = 'RATE_LIMITED', message = 'too many requests, please slow down' } = {}) {
      return (req, _res, next) => {
        if (!enabled) return next();
        const key = keyFn(req);
        if (!key) return next();
        const result = this.checkAndRecord(key);
        if (!result.allowed) {
          return next(
            tooManyRequests(code, message, {
              retryAfterSeconds: result.retryAfterSeconds,
            }),
          );
        }
        return next();
      };
    },
    reset() {
      buckets.clear();
    },
    stop() {
      clearInterval(timer);
    },
  };
}

/**
 * Per-IP Express rate limiting middleware with bounded in-memory tracking.
 */
export function createIpRateLimiter({
  windowMs = 60_000,
  max = 30,
  code = 'RATE_LIMITED',
  message = 'too many requests from this ip, please slow down',
  maxKeys = DEFAULT_MAX_KEYS,
  enabled = true,
} = {}) {
  const limiter = createWindowRateLimiter({ windowMs, max, maxKeys, enabled });
  const mw = limiter.middleware((req) => `ip:${getClientIp(req)}`, { code, message });
  mw.limiter = limiter;
  return mw;
}

/**
 * Per-authenticated-user (falling back to IP) Express rate limiting middleware.
 */
export function createUserRateLimiter({
  windowMs = 60_000,
  max = 20,
  code = 'RATE_LIMITED',
  message = 'too many requests, please slow down',
  maxKeys = DEFAULT_MAX_KEYS,
  enabled = true,
} = {}) {
  const limiter = createWindowRateLimiter({ windowMs, max, maxKeys, enabled });
  const mw = limiter.middleware(
    (req) => (req.auth?.user?.id ? `user:${req.auth.user.id}` : `ip:${getClientIp(req)}`),
    { code, message },
  );
  mw.limiter = limiter;
  return mw;
}

/**
 * Lightweight per-socket token-bucket rate limiter for Socket.IO signaling events.
 */
export function createSocketRateLimiter({
  capacity = 30,
  refillPerSecond = 10,
  enabled = true,
} = {}) {
  let tokens = capacity;
  let lastRefillMs = Date.now();

  return {
    consume(cost = 1) {
      if (!enabled) {
        return { allowed: true, retryAfterSeconds: 0 };
      }

      const nowMs = Date.now();
      const elapsedSeconds = Math.max(0, (nowMs - lastRefillMs) / 1000);
      if (elapsedSeconds > 0) {
        tokens = Math.min(capacity, tokens + elapsedSeconds * refillPerSecond);
        lastRefillMs = nowMs;
      }

      if (tokens < cost) {
        const deficit = cost - tokens;
        const retryAfterSeconds = Math.max(1, Math.ceil(deficit / refillPerSecond));
        return { allowed: false, retryAfterSeconds };
      }

      tokens -= cost;
      return { allowed: true, retryAfterSeconds: 0 };
    },
  };
}
