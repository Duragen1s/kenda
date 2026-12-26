import { Router } from 'express';
import { sanitizeUser } from '../db/repositories.js';
import { generateOtpCode } from '../lib/crypto.js';
import {
  badRequest,
  forbidden,
  gone,
  notFound,
  tooManyRequests,
  unauthorized,
} from '../lib/errors.js';
import {
  ensureObject,
  normalizeEmail,
  validateChannelAndTarget,
  validateDeviceLabel,
  validateDisplayName,
  validateId,
  validateOtpCode,
} from '../lib/validation.js';
import { createRequireAuth } from '../middleware/auth.js';
import { createIpRateLimiter } from '../middleware/rateLimit.js';

function fallbackDeviceLabel(req, explicitLabel) {
  if (explicitLabel) return explicitLabel;
  const ua = req.headers?.['user-agent'];
  if (typeof ua === 'string' && ua.trim() !== '') {
    return ua.trim().slice(0, 80);
  }
  return null;
}

function defaultDisplayName(channel, target) {
  if (channel === 'email') {
    const local = target.split('@')[0] || 'friend';
    const cleaned = local.replace(/[._-]+/g, ' ').trim();
    const firstWord = cleaned.split(/\s+/)[0] || 'friend';
    const truncated = firstWord.slice(0, 28);
    return truncated.charAt(0).toUpperCase() + truncated.slice(1);
  }
  return 'friend';
}

const DEMO_OAUTH_PROVIDERS = new Set(['apple', 'google', 'tiktok']);

export function createAuthRouter({ config, repos, otpRateLimiter, signaling, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const authIpLimiter =
    limiters.authIp ?? createIpRateLimiter({ windowMs: 15 * 60_000, max: 30, code: 'RATE_LIMITED' });

  router.post('/request-otp', authIpLimiter, (req, res) => {
    const { channel, target } = validateChannelAndTarget(req.body);

    const existingUser = repos.users.findByChannelTarget(channel, target);
    if (channel === 'phone' && !config.enablePhoneSignup && !existingUser) {
      throw forbidden('PHONE_SIGNUP_DISABLED', 'phone sign in is not supported in your country');
    }

    const rateResult = otpRateLimiter.checkAndRecord(`${channel}:${target}`);
    if (!rateResult.allowed) {
      throw tooManyRequests('RATE_LIMITED', 'too many code requests, please wait a bit', {
        retryAfterSeconds: rateResult.retryAfterSeconds,
      });
    }

    const code = generateOtpCode();
    repos.otps.create({
      channel,
      target,
      code,
      maxAttempts: 5,
      ttlMs: 5 * 60 * 1000,
    });

    const payload = {
      sent: true,
      channel,
      target,
      expiresInSeconds: 300,
      resendAfterSeconds: 30,
    };

    if (config.devReturnOtp) {
      payload.devOtp = code;
    }

    res.status(200).json(payload);
  });

  router.post('/verify-otp', authIpLimiter, (req, res) => {
    const obj = ensureObject(req.body);
    const { channel, target } = validateChannelAndTarget(obj);
    const code = validateOtpCode(obj.code);
    const deviceLabel = validateDeviceLabel(obj.deviceLabel);

    const result = repos.otps.verify(channel, target, code);
    if (!result.ok) {
      if (result.status === 'expired' || result.status === 'consumed') {
        throw gone(
          'OTP_EXPIRED',
          result.status === 'consumed'
            ? 'verification code has already been used'
            : 'verification code has expired',
        );
      }
      if (result.status === 'max_attempts') {
        throw tooManyRequests('OTP_MAX_ATTEMPTS', 'too many attempts, request a new code');
      }
      throw unauthorized('INVALID_OTP', 'invalid verification code');
    }

    let user = repos.users.findByChannelTarget(channel, target);
    let isNewUser = false;

    if (!user) {
      isNewUser = true;
      user = repos.users.create({
        displayName: defaultDisplayName(channel, target),
        email: channel === 'email' ? target : null,
        phone: channel === 'phone' ? target : null,
        authProvider: channel,
        age: null,
        ageTier: 'unverified',
        isTeenMode: false,
        presence: 'offline',
        isDemo: false,
      });
    }

    const { token, session } = repos.sessions.create(
      user.id,
      fallbackDeviceLabel(req, deviceLabel),
    );

    res.status(200).json({
      token,
      expiresAt: session.expiresAt,
      isNewUser,
      user: sanitizeUser(user),
    });
  });

  router.post('/oauth', authIpLimiter, (req, res) => {
    if (!config.enableDemoOauth) {
      throw forbidden('DEMO_OAUTH_DISABLED', 'demo oauth exchange is disabled in this environment');
    }

    const obj = ensureObject(req.body);
    const provider = typeof obj.provider === 'string' ? obj.provider.trim().toLowerCase() : '';
    if (!DEMO_OAUTH_PROVIDERS.has(provider)) {
      throw badRequest('VALIDATION_ERROR', 'provider must be apple, google, or tiktok', {
        field: 'provider',
      });
    }

    let email = `demo-${provider}@kenda.local`;
    if (obj.email !== undefined && obj.email !== null && String(obj.email).trim() !== '') {
      const normalized = normalizeEmail(obj.email);
      if (!normalized) {
        throw badRequest('VALIDATION_ERROR', 'enter a valid email address', { field: 'email' });
      }
      email = normalized;
    }

    let requestedName = null;
    if (
      obj.displayName !== undefined &&
      obj.displayName !== null &&
      String(obj.displayName).trim() !== ''
    ) {
      requestedName = validateDisplayName(obj.displayName);
    }

    const deviceLabel = validateDeviceLabel(obj.deviceLabel);

    let user = repos.users.findByEmail(email);
    let isNewUser = false;

    if (user && user.isDemo !== true) {
      throw forbidden(
        'DEMO_OAUTH_FORBIDDEN',
        'demo oauth cannot authenticate an existing non-demo account',
      );
    }

    if (!user) {
      isNewUser = true;
      user = repos.users.create({
        displayName: requestedName ?? defaultDisplayName('email', email),
        email,
        phone: null,
        authProvider: `demo_${provider}`,
        age: null,
        ageTier: 'unverified',
        isTeenMode: false,
        presence: 'offline',
        isDemo: true,
      });
    }

    const { token, session } = repos.sessions.create(
      user.id,
      fallbackDeviceLabel(req, deviceLabel),
    );

    res.status(200).json({
      token,
      expiresAt: session.expiresAt,
      isNewUser,
      demoMode: true,
      notice: 'dev/demo oauth exchange — not verified production oauth',
      user: sanitizeUser(user),
    });
  });

  router.post('/logout', requireAuth, (req, res) => {
    const { session } = req.auth;
    repos.sessions.revokeById(session.id);
    signaling.disconnectSession(session.id);
    res.status(200).json({ loggedOut: true });
  });

  router.get('/me', requireAuth, (req, res) => {
    const { user } = req.auth;
    const friendIds = repos.getVisibleFriends(user.id, signaling.getLivePresence);
    const incoming = repos.friendRequests.listIncoming(user.id);
    const outgoing = repos.friendRequests.listOutgoing(user.id);
    const globalMute = repos.mutes.getGlobal(user.id);

    res.status(200).json({
      user: sanitizeUser(user),
      stats: {
        friendCount: friendIds.length,
        pendingIncomingRequests: incoming.length,
        pendingOutgoingRequests: outgoing.length,
        globalMuted: globalMute.active,
        globalMuteExpiresAt: globalMute.expiresAt,
      },
    });
  });

  router.get('/sessions', requireAuth, (req, res) => {
    const currentId = req.auth.session.id;
    const rows = repos.sessions.listActiveForUser(req.auth.user.id);
    const sessions = rows.map((s) => ({
      id: s.id,
      userAgent: s.deviceLabel ?? null,
      label: s.deviceLabel ?? null,
      createdAt: s.createdAt,
      lastUsedAt: s.lastUsedAt,
      expiresAt: s.expiresAt,
      isCurrent: s.id === currentId,
    }));
    res.status(200).json({ sessions });
  });

  router.delete('/sessions/:id', requireAuth, (req, res) => {
    const sessionId = validateId(req.params.id, 'id');
    const revoked = repos.sessions.revokeOwnedById(req.auth.user.id, sessionId);
    if (!revoked) {
      throw notFound('SESSION_NOT_FOUND', 'active session not found');
    }
    signaling.disconnectSession(sessionId);
    res.status(200).json({
      revoked: true,
      id: sessionId,
      wasCurrent: sessionId === req.auth.session.id,
    });
  });

  router.delete('/sessions', requireAuth, (req, res) => {
    const currentId = req.auth.session.id;
    const revokedIds = repos.sessions.revokeOtherSessions(req.auth.user.id, currentId);
    for (const id of revokedIds) {
      signaling.disconnectSession(id);
    }
    res.status(200).json({
      revokedCount: revokedIds.length,
      keptSessionId: currentId,
    });
  });

  return router;
}
