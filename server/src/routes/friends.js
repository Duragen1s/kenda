import { Router } from 'express';
import { sanitizePublicUser } from '../db/repositories.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { normalizePin } from '../lib/pin.js';
import { ensureObject, validateFriendNickname, validateId } from '../lib/validation.js';
import { createRequireAuth } from '../middleware/auth.js';
import { createIpRateLimiter, createUserRateLimiter } from '../middleware/rateLimit.js';
import { lookupUserByQuery } from './users.js';

export function createFriendsRouter({ repos, signaling, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const lookupIpLimiter =
    limiters.lookupIp ?? createIpRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });
  const lookupUserLimiter =
    limiters.lookupUser ?? createUserRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });

  // Alias of GET /api/users/lookup?pin=... or ?username=...
  router.get('/lookup', lookupIpLimiter, requireAuth, lookupUserLimiter, (req, res) => {
    const user = lookupUserByQuery({
      repos,
      viewer: req.auth.user,
      query: req.query,
    });
    res.status(200).json({ user });
  });

  router.get('/', requireAuth, (req, res) => {
    const userId = req.auth.user.id;
    const friends = repos.getVisibleFriends(userId, signaling.getLivePresence);
    const globalMute = repos.mutes.getGlobal(userId);

    res.status(200).json({
      friends,
      globalMute,
    });
  });

  router.patch('/:friendId', requireAuth, (req, res) => {
    const userId = req.auth.user.id;
    const friendId = validateId(req.params.friendId, 'friendId');
    const obj = ensureObject(req.body);

    const patch = {};
    if (Object.prototype.hasOwnProperty.call(obj, 'isFavorite')) {
      if (typeof obj.isFavorite !== 'boolean') {
        throw badRequest('VALIDATION_ERROR', 'isFavorite must be a boolean', {
          field: 'isFavorite',
        });
      }
      patch.isFavorite = obj.isFavorite;
    }
    if (Object.prototype.hasOwnProperty.call(obj, 'nickname')) {
      patch.nickname = validateFriendNickname(obj.nickname);
    }

    if (Object.keys(patch).length === 0) {
      throw badRequest('VALIDATION_ERROR', 'provide isFavorite or nickname to update');
    }

    if (
      !repos.friendships.areFriends(userId, friendId) ||
      repos.blocks.isBlockedEitherWay(userId, friendId)
    ) {
      throw notFound('FRIENDSHIP_NOT_FOUND', 'friend not found');
    }

    const updated = repos.friendships.updateMeta(userId, friendId, patch);
    if (!updated) {
      throw notFound('FRIENDSHIP_NOT_FOUND', 'friend not found');
    }

    res.status(200).json({
      friendId,
      isFavorite: updated.isFavorite,
      nickname: updated.nickname,
    });
  });

  router.delete('/:friendId', requireAuth, (req, res) => {
    const userId = req.auth.user.id;
    const friendId = validateId(req.params.friendId, 'friendId');

    const removed = repos.friendships.remove(userId, friendId);
    if (!removed) {
      throw notFound('FRIENDSHIP_NOT_FOUND', 'friend not found');
    }

    // Clear any mutual per-friend mutes
    repos.mutes.clearMute(userId, friendId);
    repos.mutes.clearMute(friendId, userId);

    res.status(200).json({
      removed: true,
      friendId,
    });
  });

  return router;
}

export function createRequestsRouter({ repos, signaling, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const requestUserLimiter =
    limiters.requestUser ?? createUserRateLimiter({ windowMs: 60_000, max: 20, code: 'RATE_LIMITED' });

  router.get('/', requireAuth, (req, res) => {
    const userId = req.auth.user.id;

    const incoming = repos.friendRequests
      .listIncoming(userId)
      .map((r) => {
        const fromUser = repos.users.findById(r.fromUserId);
        if (!fromUser) return null;
        if (repos.blocks.isBlockedEitherWay(userId, fromUser.id)) return null;
        return {
          id: r.id,
          fromUser: sanitizePublicUser(fromUser),
          status: r.status,
          createdAt: r.createdAt,
        };
      })
      .filter(Boolean);

    const outgoing = repos.friendRequests
      .listOutgoing(userId)
      .map((r) => {
        const toUser = repos.users.findById(r.toUserId);
        if (!toUser) return null;
        if (repos.blocks.isBlockedEitherWay(userId, toUser.id)) return null;
        return {
          id: r.id,
          toUser: sanitizePublicUser(toUser),
          status: r.status,
          createdAt: r.createdAt,
        };
      })
      .filter(Boolean);

    res.status(200).json({ incoming, outgoing });
  });

  router.post('/', requireAuth, requestUserLimiter, (req, res) => {
    const obj = ensureObject(req.body);
    const pin = normalizePin(obj.pin);
    if (!pin) {
      throw badRequest('INVALID_PIN', 'enter a valid 6-character pin');
    }

    const fromUser = req.auth.user;
    if (fromUser.pin === pin) {
      throw badRequest('SELF_REQUEST', 'you cannot add yourself');
    }

    const toUser = repos.users.findByPin(pin);
    if (!toUser) {
      throw notFound('USER_NOT_FOUND', 'no user found with that pin');
    }

    if (repos.blocks.isBlockedEitherWay(fromUser.id, toUser.id)) {
      throw forbidden('BLOCKED', 'cannot send a friend request to this user');
    }

    if (repos.friendships.areFriends(fromUser.id, toUser.id)) {
      throw conflict('ALREADY_FRIENDS', 'you are already friends');
    }

    const existing = repos.friendRequests.findPendingBetween(fromUser.id, toUser.id);
    if (existing) {
      throw conflict('REQUEST_EXISTS', 'a pending friend request already exists');
    }

    const created = repos.friendRequests.create(fromUser.id, toUser.id);

    signaling.emitToUser(toUser.id, 'friend:request', {
      request: {
        id: created.id,
        fromUser: sanitizePublicUser(fromUser),
        status: created.status,
        createdAt: created.createdAt,
      },
    });

    res.status(201).json({
      request: {
        id: created.id,
        toUser: sanitizePublicUser(toUser),
        status: created.status,
        createdAt: created.createdAt,
      },
    });
  });

  router.post('/:id/accept', requireAuth, (req, res) => {
    const requestId = validateId(req.params.id, 'id');
    const request = repos.friendRequests.findById(requestId);
    if (!request) {
      throw notFound('REQUEST_NOT_FOUND', 'friend request not found');
    }

    const me = req.auth.user;
    if (request.toUserId !== me.id) {
      throw forbidden('FORBIDDEN', 'only the recipient can accept this request');
    }
    if (request.status !== 'pending') {
      throw conflict('REQUEST_NOT_PENDING', 'this request is no longer pending');
    }
    if (repos.blocks.isBlockedEitherWay(request.fromUserId, request.toUserId)) {
      repos.friendRequests.respond(request.id, 'cancelled');
      throw forbidden('BLOCKED', 'cannot accept a request from a blocked user');
    }

    const sender = repos.users.findById(request.fromUserId);
    if (!sender) {
      repos.friendRequests.respond(request.id, 'cancelled');
      throw notFound('USER_NOT_FOUND', 'request sender no longer exists');
    }

    repos.friendRequests.respond(request.id, 'accepted');
    repos.friendships.create(request.fromUserId, request.toUserId);
    repos.activity.recordPair({
      fromUserId: request.fromUserId,
      toUserId: request.toUserId,
      type: 'friend_accepted',
    });

    const senderPresence = signaling.getLivePresence(sender);
    const myPresence = signaling.getLivePresence(me);

    const friendForMe = {
      ...sanitizePublicUser(sender),
      presence: senderPresence,
    };
    const friendForSender = {
      ...sanitizePublicUser(me),
      presence: myPresence,
    };

    signaling.emitToUser(sender.id, 'friend:accepted', { friend: friendForSender });
    signaling.emitToUser(me.id, 'friend:accepted', { friend: friendForMe });

    res.status(200).json({
      accepted: true,
      friend: friendForMe,
    });
  });

  router.post('/:id/decline', requireAuth, (req, res) => {
    const requestId = validateId(req.params.id, 'id');
    const request = repos.friendRequests.findById(requestId);
    if (!request) {
      throw notFound('REQUEST_NOT_FOUND', 'friend request not found');
    }

    if (request.toUserId !== req.auth.user.id) {
      throw forbidden('FORBIDDEN', 'only the recipient can decline this request');
    }
    if (request.status !== 'pending') {
      throw conflict('REQUEST_NOT_PENDING', 'this request is no longer pending');
    }

    repos.friendRequests.respond(request.id, 'declined');
    res.status(200).json({
      declined: true,
      id: request.id,
    });
  });

  return router;
}
