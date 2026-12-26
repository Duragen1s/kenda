import { Server } from 'socket.io';
import { extractBearerToken } from '../middleware/auth.js';
import { registerSignalingHandlers } from './handlers.js';

/**
 * Lightweight no-op signaling controller used when Express app is mounted without Socket.IO.
 */
export function createNoopSignalingController(repos) {
  return {
    io: null,
    emitToUser() {},
    emitToFriends() {},
    getLivePresence(user) {
      if (!user) return 'offline';
      const globalMute = repos.mutes.getGlobal(user.id);
      if (globalMute.active && user.presence === 'online') return 'dnd';
      return user.presence ?? 'offline';
    },
    setLivePresence() {},
    disconnectSession() {},
    disconnectUser() {},
    close() {
      return Promise.resolve();
    },
  };
}

export function createSignalingServer({ httpServer, config, repos }) {
  const isWildcard = config.corsOrigins.includes('*');
  const corsConfig = isWildcard
    ? {
        origin: config.isProd ? false : '*',
        credentials: false,
      }
    : {
        origin: config.corsOrigins,
        credentials: true,
      };

  const io = new Server(httpServer, {
    cors: corsConfig,
    maxHttpBufferSize: 100 * 1024, // 100 KB guard
  });

  const socketsByUser = new Map();
  const socketsBySession = new Map();
  const livePresenceByUser = new Map();

  function trackSocket(socket) {
    const { userId, sessionId } = socket.data;
    if (!socketsByUser.has(userId)) socketsByUser.set(userId, new Set());
    socketsByUser.get(userId).add(socket);

    if (!socketsBySession.has(sessionId)) socketsBySession.set(sessionId, new Set());
    socketsBySession.get(sessionId).add(socket);
  }

  function untrackSocket(socket) {
    const { userId, sessionId } = socket.data;
    const userSet = socketsByUser.get(userId);
    if (userSet) {
      userSet.delete(socket);
      if (userSet.size === 0) socketsByUser.delete(userId);
    }

    const sessionSet = socketsBySession.get(sessionId);
    if (sessionSet) {
      sessionSet.delete(socket);
      if (sessionSet.size === 0) socketsBySession.delete(sessionId);
    }

    return userSet ? userSet.size : 0;
  }

  const controller = {
    io,
    emitToUser(userId, event, payload) {
      io.to(`user:${userId}`).emit(event, payload);
    },
    emitToFriends(userId, event, payload) {
      const friendIds = repos.friendships.listFriendIds(userId);
      for (const friendId of friendIds) {
        if (repos.blocks.isBlockedEitherWay(userId, friendId)) continue;
        io.to(`user:${friendId}`).emit(event, payload);
      }
    },
    getLivePresence(user) {
      if (!user) return 'offline';
      const connected = (socketsByUser.get(user.id)?.size ?? 0) > 0;
      const globalMute = repos.mutes.getGlobal(user.id);
      if (connected) {
        if (globalMute.active) return 'dnd';
        return livePresenceByUser.get(user.id) ?? 'online';
      }
      if (globalMute.active && user.presence === 'online') return 'dnd';
      return user.presence ?? 'offline';
    },
    setLivePresence(userId, status) {
      livePresenceByUser.set(userId, status);
    },
    disconnectSession(sessionId) {
      const set = socketsBySession.get(sessionId);
      if (!set) return;
      for (const socket of Array.from(set)) {
        socket.disconnect(true);
      }
    },
    disconnectUser(userId) {
      const set = socketsByUser.get(userId);
      if (!set) return;
      for (const socket of Array.from(set)) {
        socket.disconnect(true);
      }
    },
    close() {
      return new Promise((resolve) => {
        io.close(() => resolve());
      });
    },
  };

  // Handshake authentication middleware
  io.use((socket, next) => {
    const authToken =
      typeof socket.handshake.auth?.token === 'string'
        ? socket.handshake.auth.token.trim()
        : null;
    const headerToken = extractBearerToken(socket.handshake.headers?.authorization);
    const rawToken = authToken || headerToken;

    if (!rawToken) {
      return next(new Error('UNAUTHORIZED'));
    }

    const found = repos.sessions.findValidByRawToken(rawToken);
    if (!found) {
      return next(new Error('UNAUTHORIZED'));
    }

    socket.data.userId = found.user.id;
    socket.data.sessionId = found.session.id;
    return next();
  });

  io.on('connection', (socket) => {
    const { userId } = socket.data;
    socket.join(`user:${userId}`);
    trackSocket(socket);

    const nowIso = new Date().toISOString();
    const globalMute = repos.mutes.getGlobal(userId);
    const initialStatus = globalMute.active ? 'dnd' : 'online';
    livePresenceByUser.set(userId, initialStatus);
    repos.users.updatePresence(userId, initialStatus, nowIso);

    controller.emitToFriends(userId, 'presence:update', {
      userId,
      status: initialStatus,
      lastSeenAt: nowIso,
    });

    registerSignalingHandlers({ socket, repos, config, controller });

    socket.on('disconnect', () => {
      const remaining = untrackSocket(socket);
      if (remaining > 0) return;

      const disconnectedAt = new Date().toISOString();
      livePresenceByUser.delete(userId);

      // End any active/invited live calls involving the user
      const activeCalls = repos.callLogs.findActiveCallsForUser(userId);
      for (const call of activeCalls) {
        const peerId = call.callerId === userId ? call.calleeId : call.callerId;
        const wasActive = call.status === 'active';
        const ended = repos.callLogs.markEnded(call.callId, 'ended', 'disconnect', disconnectedAt);
        repos.activity.recordPair({
          fromUserId: call.callerId,
          toUserId: call.calleeId,
          type: wasActive ? 'call_completed' : 'call_missed',
          durationSec:
            wasActive && ended?.durationMs != null ? Math.round(ended.durationMs / 1000) : null,
          callId: call.callId,
          createdAt: disconnectedAt,
        });
        if (!repos.blocks.isBlockedEitherWay(userId, peerId)) {
          controller.emitToUser(peerId, 'call:end', {
            callId: call.callId,
            fromUserId: userId,
            reason: 'disconnect',
          });
        }
      }

      if (repos.users.findById(userId)) {
        repos.users.updatePresence(userId, 'offline', disconnectedAt);
        controller.emitToFriends(userId, 'presence:update', {
          userId,
          status: 'offline',
          lastSeenAt: disconnectedAt,
        });
      }
    });
  });

  return controller;
}
