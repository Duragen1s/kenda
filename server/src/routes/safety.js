import { Router } from 'express';
import { badRequest, notFound } from '../lib/errors.js';
import { ensureObject, validateId, validateQuietHours } from '../lib/validation.js';
import { createRequireAuth } from '../middleware/auth.js';
import { createUserRateLimiter } from '../middleware/rateLimit.js';

function resolveMuteExpiresAt(obj) {
  const hasDuration = Object.prototype.hasOwnProperty.call(obj, 'durationMinutes');
  const hasUntil = Object.prototype.hasOwnProperty.call(obj, 'until');

  if (!hasDuration && !hasUntil) {
    throw badRequest('VALIDATION_ERROR', 'provide durationMinutes or until (or null for forever)');
  }

  if (hasUntil) {
    if (obj.until === null) return null;
    if (typeof obj.until !== 'string') {
      throw badRequest('VALIDATION_ERROR', 'until must be an iso timestamp or null', {
        field: 'until',
      });
    }
    const ts = Date.parse(obj.until);
    if (Number.isNaN(ts) || ts <= Date.now()) {
      throw badRequest('VALIDATION_ERROR', 'until must be a future iso timestamp', {
        field: 'until',
      });
    }
    return new Date(ts).toISOString();
  }

  if (obj.durationMinutes === null) return null;
  if (
    typeof obj.durationMinutes !== 'number' ||
    !Number.isInteger(obj.durationMinutes) ||
    obj.durationMinutes < 1 ||
    obj.durationMinutes > 525_600
  ) {
    throw badRequest('VALIDATION_ERROR', 'durationMinutes must be a positive integer or null', {
      field: 'durationMinutes',
    });
  }
  return new Date(Date.now() + obj.durationMinutes * 60_000).toISOString();
}

export function createMutesRouter({ repos, signaling }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);

  router.get('/', requireAuth, (req, res) => {
    res.status(200).json(repos.mutes.listForUser(req.auth.user.id));
  });

  router.put('/', requireAuth, (req, res) => {
    const obj = ensureObject(req.body);
    const userId = req.auth.user.id;
    const hasScope = Object.prototype.hasOwnProperty.call(obj, 'scope') && obj.scope !== undefined;
    const hasQuietHours = Object.prototype.hasOwnProperty.call(obj, 'quietHours');

    let updatedQuietHours = null;
    if (hasQuietHours) {
      const validated = validateQuietHours(obj.quietHours);
      updatedQuietHours = repos.users.updateQuietHours(userId, validated);
      if (!hasScope) {
        signaling.emitToUser(userId, 'mute:updated', {
          scope: 'quiet_hours',
          quietHours: updatedQuietHours,
        });
        return res.status(200).json({ quietHours: updatedQuietHours });
      }
    }

    const scope = typeof obj.scope === 'string' ? obj.scope.trim().toLowerCase() : '';

    if (scope !== 'global' && scope !== 'friend') {
      throw badRequest('VALIDATION_ERROR', 'scope must be global or friend', { field: 'scope' });
    }

    let targetUserId = null;
    if (scope === 'friend') {
      const friendId = validateId(obj.friendId, 'friendId');
      if (!repos.friendships.areFriends(userId, friendId)) {
        throw notFound('FRIENDSHIP_NOT_FOUND', 'friend not found');
      }
      targetUserId = friendId;
    }

    const expiresAt = resolveMuteExpiresAt(obj);
    repos.mutes.setMute(userId, targetUserId, expiresAt);

    const mute = {
      scope,
      friendId: targetUserId,
      active: true,
      expiresAt,
    };

    signaling.emitToUser(userId, 'mute:updated', mute);
    if (scope === 'global') {
      signaling.emitToFriends(userId, 'presence:update', {
        userId,
        status: 'dnd',
        lastSeenAt: new Date().toISOString(),
      });
    }

    const response = { mute };
    if (updatedQuietHours !== null) {
      response.quietHours = updatedQuietHours;
    }
    res.status(200).json(response);
  });

  // Register /global BEFORE /:friendId
  router.delete('/global', requireAuth, (req, res) => {
    const userId = req.auth.user.id;
    repos.mutes.clearMute(userId, null);

    signaling.emitToUser(userId, 'mute:updated', {
      scope: 'global',
      friendId: null,
      active: false,
      expiresAt: null,
    });

    const user = repos.users.findById(userId);
    if (user) {
      const restored = signaling.getLivePresence(user);
      signaling.emitToFriends(userId, 'presence:update', {
        userId,
        status: restored,
        lastSeenAt: new Date().toISOString(),
      });
    }

    res.status(200).json({ unmuted: true, scope: 'global' });
  });

  router.delete('/:friendId', requireAuth, (req, res) => {
    const userId = req.auth.user.id;
    const friendId = validateId(req.params.friendId, 'friendId');
    repos.mutes.clearMute(userId, friendId);

    signaling.emitToUser(userId, 'mute:updated', {
      scope: 'friend',
      friendId,
      active: false,
      expiresAt: null,
    });

    res.status(200).json({ unmuted: true, scope: 'friend', friendId });
  });

  return router;
}

export function createBlocksRouter({ repos, signaling }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);

  router.get('/', requireAuth, (req, res) => {
    const rows = repos.blocks.listForUser(req.auth.user.id);
    const blocks = rows
      .map((b) => {
        const blocked = repos.users.findById(b.blockedId);
        if (!blocked) return null;
        return {
          userId: blocked.id,
          pin: blocked.pin,
          displayName: blocked.displayName,
          createdAt: b.createdAt,
        };
      })
      .filter(Boolean);

    res.status(200).json({ blocks });
  });

  router.post('/:userId', requireAuth, (req, res) => {
    const blockerId = req.auth.user.id;
    const blockedId = validateId(req.params.userId, 'userId');

    if (blockerId === blockedId) {
      throw badRequest('SELF_BLOCK', 'you cannot block yourself');
    }

    const target = repos.users.findById(blockedId);
    if (!target) {
      throw notFound('USER_NOT_FOUND', 'user not found');
    }

    const nowIso = new Date().toISOString();
    const activeCalls = repos.callLogs.findActiveCallsBetween(blockerId, blockedId);
    for (const call of activeCalls) {
      const wasActive = call.status === 'active';
      const ended = repos.callLogs.markEnded(call.callId, 'ended', 'blocked', nowIso);
      repos.activity.recordPair({
        fromUserId: call.callerId,
        toUserId: call.calleeId,
        type: wasActive ? 'call_completed' : 'call_missed',
        durationSec: wasActive && ended?.durationMs != null ? Math.round(ended.durationMs / 1000) : null,
        callId: call.callId,
        createdAt: nowIso,
      });
      if (signaling) {
        const payload = {
          callId: call.callId,
          fromUserId: blockerId,
          reason: 'blocked',
        };
        signaling.emitToUser(blockerId, 'call:end', payload);
        signaling.emitToUser(blockedId, 'call:end', payload);
      }
    }

    repos.blocks.block(blockerId, blockedId);
    res.status(201).json({ blocked: true, userId: blockedId });
  });

  router.delete('/:userId', requireAuth, (req, res) => {
    const blockerId = req.auth.user.id;
    const blockedId = validateId(req.params.userId, 'userId');
    repos.blocks.unblock(blockerId, blockedId);
    res.status(200).json({ unblocked: true, userId: blockedId });
  });

  return router;
}

export function createReportsRouter({ repos, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const reportUserLimiter =
    limiters.reportUser ?? createUserRateLimiter({ windowMs: 60_000, max: 10, code: 'RATE_LIMITED' });

  router.post('/', requireAuth, reportUserLimiter, (req, res) => {
    const obj = ensureObject(req.body);
    const reporterId = req.auth.user.id;
    const reportedUserId = validateId(obj.reportedUserId, 'reportedUserId');

    if (reporterId === reportedUserId) {
      throw badRequest('SELF_REPORT', 'you cannot report yourself');
    }

    const target = repos.users.findById(reportedUserId);
    if (!target) {
      throw notFound('USER_NOT_FOUND', 'user not found');
    }

    let reason = 'harassment';
    if (obj.reason !== undefined && obj.reason !== null) {
      if (typeof obj.reason !== 'string') {
        throw badRequest('VALIDATION_ERROR', 'reason must be a string', { field: 'reason' });
      }
      const trimmed = obj.reason.trim();
      if (trimmed.length < 1 || trimmed.length > 200) {
        throw badRequest('VALIDATION_ERROR', 'reason must be 1 to 200 characters', {
          field: 'reason',
        });
      }
      reason = trimmed;
    }

    let details = null;
    if (obj.details !== undefined && obj.details !== null) {
      if (typeof obj.details !== 'string') {
        throw badRequest('VALIDATION_ERROR', 'details must be a string', { field: 'details' });
      }
      const trimmed = obj.details.trim();
      if (trimmed.length > 500) {
        throw badRequest('VALIDATION_ERROR', 'details must be 500 characters or fewer', {
          field: 'details',
        });
      }
      details = trimmed || null;
    }

    const report = repos.reports.create({
      reporterId,
      reportedUserId,
      reason,
      details,
    });

    res.status(201).json({
      reported: true,
      reportId: report.id,
    });
  });

  return router;
}
