import { Router } from 'express';
import { sanitizePublicUser, sanitizeUser } from '../db/repositories.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { normalizePin } from '../lib/pin.js';
import {
  ensureObject,
  generateUsernameSuggestions,
  normalizeUsername,
  validateAge,
  validateAvatarColor,
  validateAvatarPreset,
  validateAvatarUrl,
  validateDiscoverableByUsername,
  validateDisplayName,
  validateStatusText,
  validateUsername,
} from '../lib/validation.js';
import { createRequireAuth } from '../middleware/auth.js';
import { createIpRateLimiter, createUserRateLimiter } from '../middleware/rateLimit.js';

/**
 * Shared lookup handler supporting ?pin=XXX-XXX, ?pin=@username, and ?username=foo.
 * Enforces block privacy and discoverableByUsername === false (only visible to self or existing friends).
 */
export function lookupUserByQuery({ repos, viewer, query }) {
  const rawUsername = typeof query.username === 'string' ? query.username.trim() : '';
  const rawPin = typeof query.pin === 'string' ? query.pin.trim() : '';

  const isUsernameLookup = Boolean(rawUsername) || rawPin.startsWith('@');
  if (isUsernameLookup) {
    const candidate = rawUsername || rawPin;
    const username = normalizeUsername(candidate);
    if (!username) {
      throw badRequest(
        'INVALID_USERNAME',
        'username must be 3 to 24 characters using lowercase letters, numbers, or underscores',
      );
    }

    const target = repos.users.findByUsername(username);
    if (!target) {
      throw notFound('USER_NOT_FOUND', 'no user found with that username');
    }

    if (target.id !== viewer.id && repos.blocks.isBlockedEitherWay(viewer.id, target.id)) {
      throw notFound('USER_NOT_FOUND', 'no user found with that username');
    }

    const isFriend = target.id !== viewer.id && repos.friendships.areFriends(viewer.id, target.id);
    const discoverable =
      typeof target.discoverableByUsername === 'boolean'
        ? target.discoverableByUsername
        : !target.isTeenMode;

    if (target.id !== viewer.id && !isFriend && !discoverable) {
      throw notFound('USER_NOT_FOUND', 'no user found with that username');
    }

    return {
      ...sanitizePublicUser(target),
      relationship: repos.getRelationship(viewer.id, target.id),
    };
  }

  const pin = normalizePin(rawPin);
  if (!pin) {
    throw badRequest('INVALID_PIN', 'enter a valid 6-character pin');
  }

  const target = repos.users.findByPin(pin);
  if (!target) {
    throw notFound('USER_NOT_FOUND', 'no user found with that pin');
  }

  // Do not leak blocker/blocked status
  if (target.id !== viewer.id && repos.blocks.isBlockedEitherWay(viewer.id, target.id)) {
    throw notFound('USER_NOT_FOUND', 'no user found with that pin');
  }

  return {
    ...sanitizePublicUser(target),
    relationship: repos.getRelationship(viewer.id, target.id),
  };
}

export function createUsersRouter({ repos, signaling, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const lookupIpLimiter =
    limiters.lookupIp ?? createIpRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });
  const lookupUserLimiter =
    limiters.lookupUser ?? createUserRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });
  const rotatePinLimiter =
    limiters.rotatePinUser ?? createUserRateLimiter({ windowMs: 60_000, max: 10, code: 'RATE_LIMITED' });

  router.get('/check-username', lookupIpLimiter, requireAuth, lookupUserLimiter, (req, res) => {
    const raw = typeof req.query.username === 'string' ? req.query.username.trim() : '';
    const cleaned = raw.replace(/^@+/, '').toLowerCase();

    if (!cleaned) {
      return res.status(200).json({
        username: '',
        valid: false,
        available: false,
        reason: 'username is required',
        suggestions: [],
      });
    }

    const normalized = normalizeUsername(cleaned);
    if (!normalized) {
      return res.status(200).json({
        username: cleaned,
        valid: false,
        available: false,
        reason: 'username must be 3 to 24 characters using lowercase letters, numbers, or underscores',
        suggestions: [],
      });
    }

    const taken = repos.users.isUsernameTaken(normalized, req.auth.user.id);
    if (!taken) {
      return res.status(200).json({
        username: normalized,
        valid: true,
        available: true,
        suggestions: [],
      });
    }

    const suggestions = generateUsernameSuggestions(
      normalized,
      (candidate) => repos.users.isUsernameTaken(candidate, req.auth.user.id),
      3,
    );

    return res.status(200).json({
      username: normalized,
      valid: true,
      available: false,
      reason: 'username is already taken',
      suggestions,
    });
  });

  router.patch('/me/age', requireAuth, (req, res) => {
    const user = req.auth.user;
    if (user.ageRestricted === true || user.ageTier === 'restricted') {
      throw forbidden('AGE_RESTRICTED', 'sorry, you must be 13 or older to continue');
    }
    if (user.ageTier === 'teen' || user.ageTier === 'adult' || user.age !== null) {
      throw conflict('AGE_ALREADY_SET', 'age has already been verified and cannot be changed');
    }

    const obj = ensureObject(req.body);
    const age = validateAge(obj.age);

    if (age < 13) {
      repos.users.markAgeRestricted(user.id);
      throw forbidden('AGE_RESTRICTED', 'sorry, you must be 13 or older to continue');
    }

    const updated = repos.users.updateAge(user.id, age);
    res.status(200).json({
      user: sanitizeUser(updated),
    });
  });

  router.post('/me/rotate-pin', requireAuth, rotatePinLimiter, (req, res) => {
    const updated = repos.users.rotatePin(req.auth.user.id);
    if (!updated) {
      throw notFound('USER_NOT_FOUND', 'user not found');
    }
    res.status(200).json({
      user: sanitizeUser(updated),
    });
  });

  router.get('/me/export', requireAuth, (req, res) => {
    const user = req.auth.user;
    const userId = user.id;

    const friends = repos.friendships.listForUser(userId).map((rel) => {
      const friend = repos.users.findById(rel.friendId);
      return {
        friendId: rel.friendId,
        pin: friend?.pin ?? null,
        username: friend?.username ?? null,
        displayName: friend?.displayName ?? 'Deleted user',
        isFavorite: Boolean(rel.isFavorite),
        nickname: rel.nickname ?? null,
        createdAt: rel.createdAt,
      };
    });

    const incoming = repos.friendRequests.listIncoming(userId).map((r) => {
      const from = repos.users.findById(r.fromUserId);
      return {
        id: r.id,
        fromUser: from
          ? { id: from.id, pin: from.pin, username: from.username ?? null, displayName: from.displayName }
          : { id: r.fromUserId, pin: null, username: null, displayName: 'Deleted user' },
        status: r.status,
        createdAt: r.createdAt,
      };
    });

    const outgoing = repos.friendRequests.listOutgoing(userId).map((r) => {
      const to = repos.users.findById(r.toUserId);
      return {
        id: r.id,
        toUser: to
          ? { id: to.id, pin: to.pin, username: to.username ?? null, displayName: to.displayName }
          : { id: r.toUserId, pin: null, username: null, displayName: 'Deleted user' },
        status: r.status,
        createdAt: r.createdAt,
      };
    });

    const blocks = repos.blocks.listForUser(userId).map((b) => {
      const blocked = repos.users.findById(b.blockedId);
      return {
        userId: b.blockedId,
        pin: blocked?.pin ?? null,
        username: blocked?.username ?? null,
        displayName: blocked?.displayName ?? 'Deleted user',
        createdAt: b.createdAt,
      };
    });

    const activity = repos.activity.listForUser(userId, { filter: 'all', limit: 200 });

    const reports = repos.reports.listByReporter(userId).map((r) => ({
      id: r.id,
      reportedUserId: r.reportedUserId,
      reason: r.reason,
      details: r.details ?? null,
      status: r.status,
      createdAt: r.createdAt,
    }));

    const feedback = repos.feedback.listByUser(userId).map((f) => ({
      id: f.id,
      topic: f.topic,
      message: f.message,
      includeDiagnostics: Boolean(f.includeDiagnostics),
      diagnostics: f.diagnostics ?? null,
      createdAt: f.createdAt,
    }));

    const currentSessionId = req.auth.session.id;
    const sessions = repos.sessions.listActiveForUser(userId).map((s) => ({
      id: s.id,
      label: s.deviceLabel ?? null,
      createdAt: s.createdAt,
      lastUsedAt: s.lastUsedAt,
      expiresAt: s.expiresAt,
      isCurrent: s.id === currentSessionId,
    }));

    res.setHeader('Content-Disposition', 'attachment; filename="kenda-data-export.json"');
    res.status(200).json({
      exportedAt: new Date().toISOString(),
      profile: sanitizeUser(user),
      friends,
      friendRequests: { incoming, outgoing },
      mutes: repos.mutes.listForUser(userId),
      blocks,
      activity,
      reports,
      feedback,
      sessions,
    });
  });

  router.patch('/me', requireAuth, (req, res) => {
    const obj = ensureObject(req.body);
    const patch = {};

    if (Object.prototype.hasOwnProperty.call(obj, 'displayName')) {
      patch.displayName = validateDisplayName(obj.displayName);
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'username')) {
      const normalized = validateUsername(obj.username);
      if (normalized !== null && repos.users.isUsernameTaken(normalized, req.auth.user.id)) {
        throw conflict('USERNAME_TAKEN', 'that username is already taken');
      }
      patch.username = normalized;
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'statusText')) {
      patch.statusText = validateStatusText(obj.statusText);
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'discoverableByUsername')) {
      patch.discoverableByUsername = validateDiscoverableByUsername(obj.discoverableByUsername);
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'avatarUrl')) {
      patch.avatarUrl = validateAvatarUrl(obj.avatarUrl);
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'avatarColor')) {
      patch.avatarColor = validateAvatarColor(obj.avatarColor);
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'avatarPreset')) {
      patch.avatarPreset = validateAvatarPreset(obj.avatarPreset);
    }

    if (Object.keys(patch).length === 0) {
      throw badRequest('VALIDATION_ERROR', 'provide at least one field to update');
    }

    const updated = repos.users.updateProfile(req.auth.user.id, patch);
    res.status(200).json({
      user: sanitizeUser(updated),
    });
  });

  router.delete('/me', requireAuth, (req, res) => {
    const userId = req.auth.user.id;
    const nowIso = new Date().toISOString();

    // Notify friends before deleting friendships
    signaling.emitToFriends(userId, 'presence:update', {
      userId,
      status: 'offline',
      lastSeenAt: nowIso,
    });
    signaling.disconnectUser(userId);
    repos.users.deleteCascade(userId);

    res.status(200).json({ deleted: true });
  });

  router.get('/lookup', lookupIpLimiter, requireAuth, lookupUserLimiter, (req, res) => {
    const user = lookupUserByQuery({
      repos,
      viewer: req.auth.user,
      query: req.query,
    });
    res.status(200).json({ user });
  });

  return router;
}
