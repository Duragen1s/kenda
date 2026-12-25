import { Router } from 'express';
import { sanitizePublicUser, sanitizeUser } from '../db/repositories.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { normalizePin } from '../lib/pin.js';
import {
  ensureObject,
  validateAge,
  validateAvatarColor,
  validateAvatarPreset,
  validateAvatarUrl,
  validateDisplayName,
} from '../lib/validation.js';
import { createRequireAuth } from '../middleware/auth.js';
import { createIpRateLimiter, createUserRateLimiter } from '../middleware/rateLimit.js';

export function createUsersRouter({ repos, signaling, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const lookupIpLimiter =
    limiters.lookupIp ?? createIpRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });
  const lookupUserLimiter =
    limiters.lookupUser ?? createUserRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });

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

  router.patch('/me', requireAuth, (req, res) => {
    const obj = ensureObject(req.body);
    const patch = {};

    if (Object.prototype.hasOwnProperty.call(obj, 'displayName')) {
      patch.displayName = validateDisplayName(obj.displayName);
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
    const pin = normalizePin(req.query.pin);
    if (!pin) {
      throw badRequest('INVALID_PIN', 'enter a valid 6-character pin');
    }

    const target = repos.users.findByPin(pin);
    if (!target) {
      throw notFound('USER_NOT_FOUND', 'no user found with that pin');
    }

    // Do not leak blocker/blocked status
    if (target.id !== req.auth.user.id && repos.blocks.isBlockedEitherWay(req.auth.user.id, target.id)) {
      throw notFound('USER_NOT_FOUND', 'no user found with that pin');
    }

    const relationship = repos.getRelationship(req.auth.user.id, target.id);
    res.status(200).json({
      user: {
        ...sanitizePublicUser(target),
        relationship,
      },
    });
  });

  return router;
}
