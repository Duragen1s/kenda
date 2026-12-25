import { unauthorized } from '../lib/errors.js';

export function extractBearerToken(headerValue) {
  if (typeof headerValue !== 'string' || headerValue.length > 256) return null;
  const match = headerValue.match(/^Bearer\s+(\S+)$/i);
  return match ? match[1] : null;
}

/**
 * Populates req.auth = { user, session, token } when a valid bearer token is provided.
 * Does not reject unauthenticated requests.
 */
export function createOptionalAuth(repos) {
  return function optionalAuth(req, _res, next) {
    const rawToken = extractBearerToken(req.headers.authorization);
    if (!rawToken) return next();

    const found = repos.sessions.findValidByRawToken(rawToken);
    if (found) {
      req.auth = {
        user: found.user,
        session: found.session,
        token: rawToken,
      };
    }
    return next();
  };
}

/**
 * Strictly requires a valid, unrevoked, unexpired bearer token.
 */
export function createRequireAuth(repos) {
  return function requireAuth(req, _res, next) {
    const rawToken = extractBearerToken(req.headers.authorization);
    if (!rawToken) {
      return next(unauthorized('UNAUTHORIZED', 'authentication required'));
    }

    const found = repos.sessions.findValidByRawToken(rawToken);
    if (!found) {
      return next(unauthorized('UNAUTHORIZED', 'invalid or expired session token'));
    }

    req.auth = {
      user: found.user,
      session: found.session,
      token: rawToken,
    };
    return next();
  };
}
