import { newId } from '../lib/crypto.js';
import { validateEmojiPing, validatePresenceStatus } from '../lib/validation.js';
import { createSocketRateLimiter } from '../middleware/rateLimit.js';

const ALLOWED_SDP_TYPES = new Set(['offer', 'answer', 'pranswer', 'rollback']);
const MAX_SDP_LENGTH = 65_536;
const MAX_CANDIDATE_LENGTH = 4_096;

function respond(socket, ack, payload) {
  if (typeof ack === 'function') {
    ack(payload);
    return;
  }
  if (!payload.ok && payload.error) {
    socket.emit('error', payload.error);
  }
}

function fail(socket, ack, code, message) {
  respond(socket, ack, { ok: false, error: { code, message } });
}

function isPlainObject(value) {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value);
}

function validatePeerId(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length > 0 && trimmed.length <= 100 ? trimmed : null;
}

function validateSessionOrCallId(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length > 0 && trimmed.length <= 128 ? trimmed : null;
}

function isExactPair(log, userA, userB) {
  return (
    (log.callerId === userA && log.calleeId === userB) ||
    (log.calleeId === userA && log.callerId === userB)
  );
}

function validateSdp(value) {
  if (!isPlainObject(value)) return null;
  if (!ALLOWED_SDP_TYPES.has(value.type)) return null;
  if (typeof value.sdp !== 'string' || value.sdp.length > MAX_SDP_LENGTH) return null;
  if (value.type !== 'rollback' && value.sdp.length === 0) return null;
  return { type: value.type, sdp: value.sdp };
}

function validateIceCandidate(value) {
  if (!isPlainObject(value)) return null;
  if (typeof value.candidate !== 'string' || value.candidate.length > MAX_CANDIDATE_LENGTH) {
    return null;
  }
  const sanitized = { candidate: value.candidate };
  if (value.sdpMid !== undefined) {
    if (value.sdpMid !== null && (typeof value.sdpMid !== 'string' || value.sdpMid.length > 64)) {
      return null;
    }
    sanitized.sdpMid = value.sdpMid;
  }
  if (value.sdpMLineIndex !== undefined) {
    if (
      value.sdpMLineIndex !== null &&
      (typeof value.sdpMLineIndex !== 'number' ||
        !Number.isInteger(value.sdpMLineIndex) ||
        value.sdpMLineIndex < 0 ||
        value.sdpMLineIndex > 100)
    ) {
      return null;
    }
    sanitized.sdpMLineIndex = value.sdpMLineIndex;
  }
  return sanitized;
}

export function registerSignalingHandlers({ socket, repos, config, controller }) {
  const fromUserId = socket.data.userId;
  const socketLimiter = createSocketRateLimiter({ capacity: 30, refillPerSecond: 10 });

  function checkRateLimit(ack) {
    const result = socketLimiter.consume(1);
    if (!result.allowed) {
      fail(socket, ack, 'RATE_LIMITED', 'too many signaling events, slow down');
      return false;
    }
    return true;
  }

  function authorizePeer(rawToUserId) {
    const toUserId = validatePeerId(rawToUserId);
    if (!toUserId || toUserId === fromUserId) {
      return { ok: false, code: 'FORBIDDEN_PEER', message: 'cannot reach this user' };
    }
    const peer = repos.users.findById(toUserId);
    if (!peer) {
      return { ok: false, code: 'FORBIDDEN_PEER', message: 'cannot reach this user' };
    }
    if (
      !repos.friendships.areFriends(fromUserId, toUserId) ||
      repos.blocks.isBlockedEitherWay(fromUserId, toUserId)
    ) {
      return { ok: false, code: 'FORBIDDEN_PEER', message: 'cannot reach this user' };
    }
    return { ok: true, toUserId, peer };
  }

  function authorizeActiveLiveCall(rawCallId, toUserId) {
    const callId = validateSessionOrCallId(rawCallId);
    if (!callId) {
      return { ok: false, code: 'VALIDATION_ERROR', message: 'callId is required' };
    }
    const log = repos.callLogs.findByCallId(callId);
    if (!log || log.type !== 'live_call') {
      return { ok: false, code: 'CALL_NOT_FOUND', message: 'no active call found' };
    }
    if (!isExactPair(log, fromUserId, toUserId)) {
      return { ok: false, code: 'FORBIDDEN_PEER', message: 'cannot access this call' };
    }
    if (log.status !== 'invited' && log.status !== 'active') {
      return { ok: false, code: 'CALL_NOT_FOUND', message: 'no active call found' };
    }
    return { ok: true, callId, log };
  }

  socket.on('presence:update', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid presence payload');
    }
    const requested = validatePresenceStatus(payload.status);
    if (!requested) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'status must be online, dnd, or in_call');
    }

    const globalMute = repos.mutes.getGlobal(fromUserId);
    const effective = requested === 'online' && globalMute.active ? 'dnd' : requested;
    const nowIso = new Date().toISOString();

    controller.setLivePresence(fromUserId, effective);
    repos.users.updatePresence(fromUserId, effective, nowIso);
    controller.emitToFriends(fromUserId, 'presence:update', {
      userId: fromUserId,
      status: effective,
      lastSeenAt: nowIso,
    });

    respond(socket, ack, { ok: true, status: effective });
  });

  socket.on('ptt:start', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid ptt payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }

    const sender = repos.users.findById(fromUserId);
    // Always assign CSPRNG sessionId server-side
    const sessionId = newId();
    const startedAt = new Date().toISOString();
    const muteInfo = repos.mutes.isMutedForSender(authz.toUserId, fromUserId);

    if (muteInfo.muted) {
      repos.callLogs.create({
        callId: sessionId,
        type: 'ptt',
        callerId: fromUserId,
        calleeId: authz.toUserId,
        status: 'suppressed_muted',
        startedAt,
      });
      return respond(socket, ack, {
        ok: true,
        sessionId,
        delivered: false,
        muted: true,
        recipientStatus: 'dnd',
      });
    }

    repos.callLogs.create({
      callId: sessionId,
      type: 'ptt',
      callerId: fromUserId,
      calleeId: authz.toUserId,
      status: 'active',
      startedAt,
    });
    repos.activity.recordPair({
      fromUserId,
      toUserId: authz.toUserId,
      type: 'ptt_ping',
      callId: sessionId,
      createdAt: startedAt,
    });

    controller.emitToUser(authz.toUserId, 'ptt:start', {
      sessionId,
      fromUserId,
      fromDisplayName: sender?.displayName ?? 'friend',
      startedAt,
    });

    respond(socket, ack, {
      ok: true,
      sessionId,
      delivered: true,
      muted: false,
    });
  });

  socket.on('ptt:stop', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid ptt payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const sessionId = validateSessionOrCallId(payload.sessionId);
    if (!sessionId) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'sessionId is required');
    }

    const log = repos.callLogs.findByCallId(sessionId);
    if (!log || log.type !== 'ptt') {
      return fail(socket, ack, 'CALL_NOT_FOUND', 'no active ptt session found');
    }
    if (!isExactPair(log, fromUserId, authz.toUserId)) {
      return fail(socket, ack, 'FORBIDDEN_PEER', 'cannot stop this ptt session');
    }
    if (log.status === 'suppressed_muted') {
      return respond(socket, ack, { ok: true, sessionId });
    }
    if (log.status !== 'active' && log.status !== 'invited') {
      return fail(socket, ack, 'CALL_NOT_FOUND', 'ptt session has already ended');
    }

    const endedAt = new Date().toISOString();
    repos.callLogs.markEnded(sessionId, 'ended', 'ptt_stop', endedAt);

    controller.emitToUser(authz.toUserId, 'ptt:stop', {
      sessionId,
      fromUserId,
      endedAt,
    });

    respond(socket, ack, { ok: true, sessionId });
  });

  socket.on('call:invite', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid call invite payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }

    const sender = repos.users.findById(fromUserId);
    // Always assign CSPRNG callId server-side
    const callId = newId();
    const createdAt = new Date().toISOString();
    const muteInfo = repos.mutes.isMutedForSender(authz.toUserId, fromUserId);

    if (muteInfo.muted) {
      repos.callLogs.create({
        callId,
        type: 'live_call',
        callerId: fromUserId,
        calleeId: authz.toUserId,
        status: 'suppressed_muted',
        startedAt: createdAt,
      });
      return respond(socket, ack, {
        ok: true,
        callId,
        delivered: false,
        muted: true,
        recipientStatus: 'dnd',
      });
    }

    repos.callLogs.create({
      callId,
      type: 'live_call',
      callerId: fromUserId,
      calleeId: authz.toUserId,
      status: 'invited',
      startedAt: createdAt,
    });

    controller.emitToUser(authz.toUserId, 'call:invite', {
      callId,
      fromUserId,
      fromDisplayName: sender?.displayName ?? 'friend',
      fromAvatarUrl: sender?.avatarUrl ?? null,
      iceServers: config.getIceServers(),
      createdAt,
    });

    respond(socket, ack, {
      ok: true,
      callId,
      delivered: true,
      muted: false,
    });
  });

  socket.on('call:accept', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid call accept payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const callId = validateSessionOrCallId(payload.callId);
    if (!callId) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'callId is required');
    }

    const log = repos.callLogs.findByCallId(callId);
    if (!log || log.type !== 'live_call' || log.status !== 'invited') {
      return fail(socket, ack, 'CALL_NOT_FOUND', 'no active call invite found');
    }
    if (log.calleeId !== fromUserId || log.callerId !== authz.toUserId) {
      return fail(socket, ack, 'FORBIDDEN_PEER', 'cannot accept this call');
    }

    const acceptedAt = new Date().toISOString();
    repos.callLogs.markAccepted(callId, acceptedAt);

    controller.emitToUser(authz.toUserId, 'call:accept', {
      callId,
      fromUserId,
      iceServers: config.getIceServers(),
      acceptedAt,
    });

    respond(socket, ack, { ok: true, callId });
  });

  socket.on('call:decline', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid call decline payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }

    const callAuthz = authorizeActiveLiveCall(payload.callId, authz.toUserId);
    if (!callAuthz.ok) {
      return fail(socket, ack, callAuthz.code, callAuthz.message);
    }

    const endedAt = new Date().toISOString();
    repos.callLogs.markEnded(callAuthz.callId, 'declined', 'declined', endedAt);
    repos.activity.recordPair({
      fromUserId: callAuthz.log.callerId,
      toUserId: callAuthz.log.calleeId,
      type: 'call_missed',
      callId: callAuthz.callId,
      createdAt: endedAt,
    });

    controller.emitToUser(authz.toUserId, 'call:decline', {
      callId: callAuthz.callId,
      fromUserId,
    });

    respond(socket, ack, { ok: true, callId: callAuthz.callId });
  });

  socket.on('call:ghost', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid call ghost payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }

    const callAuthz = authorizeActiveLiveCall(payload.callId, authz.toUserId);
    if (!callAuthz.ok) {
      return fail(socket, ack, callAuthz.code, callAuthz.message);
    }

    const endedAt = new Date().toISOString();
    repos.callLogs.markEnded(callAuthz.callId, 'ghosted', 'ghosted', endedAt);
    repos.activity.recordPair({
      fromUserId: callAuthz.log.callerId,
      toUserId: callAuthz.log.calleeId,
      type: 'call_missed',
      callId: callAuthz.callId,
      createdAt: endedAt,
    });

    controller.emitToUser(authz.toUserId, 'call:ghost', {
      callId: callAuthz.callId,
      fromUserId,
    });

    respond(socket, ack, { ok: true, callId: callAuthz.callId });
  });

  socket.on('call:end', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid call end payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const callId = validateSessionOrCallId(payload.callId);
    if (!callId) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'callId is required');
    }

    const log = repos.callLogs.findByCallId(callId);
    if (!log || log.type !== 'live_call') {
      return fail(socket, ack, 'CALL_NOT_FOUND', 'no active call found');
    }
    if (!isExactPair(log, fromUserId, authz.toUserId)) {
      return fail(socket, ack, 'FORBIDDEN_PEER', 'cannot end this call');
    }
    if (log.status === 'suppressed_muted') {
      return respond(socket, ack, { ok: true, callId });
    }
    if (log.status !== 'invited' && log.status !== 'active') {
      return fail(socket, ack, 'CALL_NOT_FOUND', 'call has already ended');
    }

    const wasActive = log.status === 'active';
    const endedAt = new Date().toISOString();
    const reason = log.callerId === fromUserId ? 'caller_end' : 'callee_end';
    const ended = repos.callLogs.markEnded(callId, 'ended', reason, endedAt);

    repos.activity.recordPair({
      fromUserId: log.callerId,
      toUserId: log.calleeId,
      type: wasActive ? 'call_completed' : 'call_missed',
      durationSec: wasActive && ended?.durationMs != null ? Math.round(ended.durationMs / 1000) : null,
      callId,
      createdAt: endedAt,
    });

    controller.emitToUser(authz.toUserId, 'call:end', {
      callId,
      fromUserId,
      reason,
    });

    respond(socket, ack, { ok: true, callId });
  });

  socket.on('webrtc:offer', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid webrtc offer payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const sdp = validateSdp(payload.sdp);
    if (!sdp) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'valid sdp object is required');
    }
    const callAuthz = authorizeActiveLiveCall(payload.callId, authz.toUserId);
    if (!callAuthz.ok) {
      return fail(socket, ack, callAuthz.code, callAuthz.message);
    }
    if (repos.mutes.isMutedForSender(authz.toUserId, fromUserId).muted) {
      return fail(socket, ack, 'PEER_MUTED', 'recipient is muted or on do not disturb');
    }

    controller.emitToUser(authz.toUserId, 'webrtc:offer', {
      callId: callAuthz.callId,
      fromUserId,
      sdp,
    });

    respond(socket, ack, { ok: true });
  });

  socket.on('webrtc:answer', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid webrtc answer payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const sdp = validateSdp(payload.sdp);
    if (!sdp) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'valid sdp object is required');
    }
    const callAuthz = authorizeActiveLiveCall(payload.callId, authz.toUserId);
    if (!callAuthz.ok) {
      return fail(socket, ack, callAuthz.code, callAuthz.message);
    }
    if (repos.mutes.isMutedForSender(authz.toUserId, fromUserId).muted) {
      return fail(socket, ack, 'PEER_MUTED', 'recipient is muted or on do not disturb');
    }

    controller.emitToUser(authz.toUserId, 'webrtc:answer', {
      callId: callAuthz.callId,
      fromUserId,
      sdp,
    });

    respond(socket, ack, { ok: true });
  });

  socket.on('webrtc:ice', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid webrtc ice payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const candidate = validateIceCandidate(payload.candidate);
    if (!candidate) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'valid ice candidate object is required');
    }
    const callAuthz = authorizeActiveLiveCall(payload.callId, authz.toUserId);
    if (!callAuthz.ok) {
      return fail(socket, ack, callAuthz.code, callAuthz.message);
    }
    if (repos.mutes.isMutedForSender(authz.toUserId, fromUserId).muted) {
      return fail(socket, ack, 'PEER_MUTED', 'recipient is muted or on do not disturb');
    }

    controller.emitToUser(authz.toUserId, 'webrtc:ice', {
      callId: callAuthz.callId,
      fromUserId,
      candidate,
    });

    respond(socket, ack, { ok: true });
  });

  socket.on('ping:emoji', (payload, ack) => {
    if (!checkRateLimit(ack)) return;
    if (!isPlainObject(payload)) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'invalid emoji ping payload');
    }
    const authz = authorizePeer(payload.toUserId);
    if (!authz.ok) {
      return fail(socket, ack, authz.code, authz.message);
    }
    const emoji = validateEmojiPing(payload.emoji);
    if (!emoji) {
      return fail(socket, ack, 'VALIDATION_ERROR', 'emoji must be one of the allowed quick pings');
    }

    const pingId = newId();
    const sentAt = new Date().toISOString();
    const muteInfo = repos.mutes.isMutedForSender(authz.toUserId, fromUserId);

    if (muteInfo.muted) {
      return respond(socket, ack, {
        ok: true,
        id: pingId,
        delivered: false,
        muted: true,
        recipientStatus: 'dnd',
        emoji,
        sentAt,
      });
    }

    const sender = repos.users.findById(fromUserId);
    repos.activity.recordPair({
      fromUserId,
      toUserId: authz.toUserId,
      type: 'emoji_ping',
      emoji,
      createdAt: sentAt,
    });

    controller.emitToUser(authz.toUserId, 'ping:emoji', {
      id: pingId,
      fromUserId,
      fromDisplayName: sender?.displayName ?? 'friend',
      fromUsername: sender?.username ?? null,
      emoji,
      sentAt,
    });

    respond(socket, ack, {
      ok: true,
      id: pingId,
      delivered: true,
      muted: false,
      emoji,
      sentAt,
    });
  });
}
