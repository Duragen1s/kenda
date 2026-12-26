import {
  generateBearerToken,
  generateSalt,
  hashOtp,
  newId,
  sha256Hex,
  timingSafeHexEqual,
} from '../lib/crypto.js';
import { generateUniquePin } from '../lib/pin.js';
import { DEFAULT_QUIET_HOURS, isInQuietHours } from '../lib/validation.js';

const OTP_TTL_MS = 5 * 60 * 1000;
const SESSION_TTL_MS = 30 * 24 * 60 * 60 * 1000;
const ACTIVITY_MAX_PER_USER = 200;
const ACTIVITY_RETENTION_MS = 30 * 24 * 60 * 60 * 1000;

export const ALLOWED_ACTIVITY_TYPES = Object.freeze([
  'call_missed',
  'call_completed',
  'ptt_ping',
  'emoji_ping',
  'friend_accepted',
]);

function normalizeQuietHoursOutput(raw) {
  if (!raw || typeof raw !== 'object') {
    return { ...DEFAULT_QUIET_HOURS };
  }
  return {
    enabled: Boolean(raw.enabled),
    startHour: Number.isInteger(raw.startHour) ? raw.startHour : DEFAULT_QUIET_HOURS.startHour,
    startMinute: Number.isInteger(raw.startMinute) ? raw.startMinute : DEFAULT_QUIET_HOURS.startMinute,
    endHour: Number.isInteger(raw.endHour) ? raw.endHour : DEFAULT_QUIET_HOURS.endHour,
    endMinute: Number.isInteger(raw.endMinute) ? raw.endMinute : DEFAULT_QUIET_HOURS.endMinute,
    tzOffsetMinutes: Number.isInteger(raw.tzOffsetMinutes)
      ? raw.tzOffsetMinutes
      : DEFAULT_QUIET_HOURS.tzOffsetMinutes,
  };
}

function resolveDiscoverable(user) {
  if (typeof user.discoverableByUsername === 'boolean') return user.discoverableByUsername;
  return !user.isTeenMode;
}

function canonicalPair(idA, idB) {
  return idA < idB ? [idA, idB] : [idB, idA];
}

function isMuteActive(mute, nowMs = Date.now()) {
  if (!mute) return false;
  if (mute.expiresAt === null || mute.expiresAt === undefined) return true;
  return new Date(mute.expiresAt).getTime() > nowMs;
}

export function sanitizeUser(user) {
  if (!user) return null;
  const result = {
    id: user.id,
    pin: user.pin,
    username: user.username ?? null,
    displayName: user.displayName,
    statusText: user.statusText ?? null,
    discoverableByUsername: resolveDiscoverable(user),
    avatarUrl: user.avatarUrl ?? null,
    email: user.email ?? null,
    phone: user.phone ?? null,
    authProvider: user.authProvider,
    age: user.age ?? null,
    ageTier: user.ageTier ?? 'unverified',
    isTeenMode: Boolean(user.isTeenMode),
    isDemo: Boolean(user.isDemo),
    createdAt: user.createdAt,
  };
  if (user.avatarColor !== undefined) result.avatarColor = user.avatarColor;
  if (user.avatarPreset !== undefined) result.avatarPreset = user.avatarPreset;
  if (user.ageRestricted) result.ageRestricted = true;
  return result;
}

export function sanitizePublicUser(user) {
  if (!user) return null;
  const result = {
    id: user.id,
    pin: user.pin,
    username: user.username ?? null,
    displayName: user.displayName,
    statusText: user.statusText ?? null,
    discoverableByUsername: resolveDiscoverable(user),
    avatarUrl: user.avatarUrl ?? null,
  };
  if (user.avatarColor !== undefined) result.avatarColor = user.avatarColor;
  if (user.avatarPreset !== undefined) result.avatarPreset = user.avatarPreset;
  return result;
}

export function createRepositories(store) {
  const { data } = store;

  function pruneExpiredMutes(nowMs = Date.now()) {
    const before = data.mutes.length;
    data.mutes = data.mutes.filter((m) => isMuteActive(m, nowMs));
    return data.mutes.length !== before;
  }

  function pruneActivityEvents(nowMs = Date.now(), targetUserIds = null) {
    if (!Array.isArray(data.activity_events)) {
      data.activity_events = [];
      return false;
    }
    const before = data.activity_events.length;
    const cutoffMs = nowMs - ACTIVITY_RETENTION_MS;

    // 1. Remove expired events (> 30 days)
    let remaining = data.activity_events.filter((e) => {
      const ts = new Date(e.createdAt).getTime();
      return !Number.isNaN(ts) && ts >= cutoffMs;
    });

    // 2. Enforce per-user cap (max 200 newest events per user)
    const countByUser = new Map();
    const toRemoveIds = new Set();
    const scopeSet = targetUserIds ? new Set(targetUserIds) : null;

    // Iterate newest-first by sorting indices or references
    const sorted = [...remaining].sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    for (const ev of sorted) {
      if (scopeSet && !scopeSet.has(ev.userId)) continue;
      const nextCount = (countByUser.get(ev.userId) ?? 0) + 1;
      countByUser.set(ev.userId, nextCount);
      if (nextCount > ACTIVITY_MAX_PER_USER) {
        toRemoveIds.add(ev.id);
      }
    }

    if (toRemoveIds.size > 0) {
      remaining = remaining.filter((ev) => !toRemoveIds.has(ev.id));
    }

    data.activity_events = remaining;
    return data.activity_events.length !== before;
  }

  const users = {
    findById(id) {
      return data.users.find((u) => u.id === id) ?? null;
    },
    findByPin(pin) {
      return data.users.find((u) => u.pin === pin) ?? null;
    },
    findByUsername(username) {
      if (typeof username !== 'string' || !username.trim()) return null;
      const normalized = username.trim().replace(/^@+/, '').toLowerCase();
      return (
        data.users.find(
          (u) => typeof u.username === 'string' && u.username.toLowerCase() === normalized,
        ) ?? null
      );
    },
    isUsernameTaken(username, excludeUserId = null) {
      const found = users.findByUsername(username);
      if (!found) return false;
      if (excludeUserId && found.id === excludeUserId) return false;
      return true;
    },
    findByEmail(email) {
      const normalized = email.toLowerCase();
      return data.users.find((u) => u.email === normalized) ?? null;
    },
    findByPhone(phone) {
      return data.users.find((u) => u.phone === phone) ?? null;
    },
    findByChannelTarget(channel, target) {
      return channel === 'email' ? users.findByEmail(target) : users.findByPhone(target);
    },
    create({
      id = newId(),
      pin = null,
      username = null,
      displayName,
      statusText = null,
      discoverableByUsername = undefined,
      avatarUrl = null,
      avatarColor = undefined,
      avatarPreset = undefined,
      email = null,
      phone = null,
      authProvider,
      age = null,
      ageTier = 'unverified',
      isTeenMode = false,
      presence = 'offline',
      isDemo = false,
      createdAt = new Date().toISOString(),
    }) {
      const assignedPin =
        pin ?? generateUniquePin((candidate) => data.users.some((u) => u.pin === candidate));
      const teenFlag = Boolean(isTeenMode);
      const user = {
        id,
        pin: assignedPin,
        username: username ? username.trim().replace(/^@+/, '').toLowerCase() : null,
        displayName,
        statusText: statusText ?? null,
        discoverableByUsername:
          discoverableByUsername !== undefined ? Boolean(discoverableByUsername) : !teenFlag,
        avatarUrl,
        ...(avatarColor !== undefined ? { avatarColor } : {}),
        ...(avatarPreset !== undefined ? { avatarPreset } : {}),
        email: email ? email.toLowerCase() : null,
        phone: phone ?? null,
        authProvider,
        age,
        ageTier,
        isTeenMode: teenFlag,
        presence,
        lastSeenAt: createdAt,
        isDemo: Boolean(isDemo),
        createdAt,
        updatedAt: createdAt,
      };
      data.users.push(user);
      store.flush();
      return user;
    },
    updateProfile(userId, patch) {
      const user = users.findById(userId);
      if (!user) return null;
      if (Object.prototype.hasOwnProperty.call(patch, 'displayName')) {
        user.displayName = patch.displayName;
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'username')) {
        user.username = patch.username;
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'statusText')) {
        user.statusText = patch.statusText;
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'discoverableByUsername')) {
        user.discoverableByUsername = Boolean(patch.discoverableByUsername);
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'avatarUrl')) {
        user.avatarUrl = patch.avatarUrl;
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'avatarColor')) {
        user.avatarColor = patch.avatarColor;
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'avatarPreset')) {
        user.avatarPreset = patch.avatarPreset;
      }
      user.updatedAt = new Date().toISOString();
      store.flush();
      return user;
    },
    rotatePin(userId) {
      const user = users.findById(userId);
      if (!user) return null;
      const oldPin = user.pin;
      const newPin = generateUniquePin(
        (candidate) => candidate === oldPin || data.users.some((u) => u.pin === candidate),
      );
      user.pin = newPin;
      user.updatedAt = new Date().toISOString();
      store.flush();
      return user;
    },
    updateAge(userId, age) {
      const user = users.findById(userId);
      if (!user) return null;
      const ageTier = age < 18 ? 'teen' : 'adult';
      user.age = age;
      user.ageTier = ageTier;
      user.isTeenMode = ageTier === 'teen';
      user.ageRestricted = false;
      // Default teen mode (13-17) accounts to non-discoverable by username for safety
      if (ageTier === 'teen') {
        user.discoverableByUsername = false;
      } else if (typeof user.discoverableByUsername !== 'boolean') {
        user.discoverableByUsername = true;
      }
      user.updatedAt = new Date().toISOString();
      store.flush();
      return user;
    },
    getQuietHours(userId) {
      const user = users.findById(userId);
      return normalizeQuietHoursOutput(user?.quietHours);
    },
    updateQuietHours(userId, quietHours) {
      const user = users.findById(userId);
      if (!user) return null;
      user.quietHours = normalizeQuietHoursOutput(quietHours);
      user.updatedAt = new Date().toISOString();
      store.flush();
      return user.quietHours;
    },
    markAgeRestricted(userId) {
      const user = users.findById(userId);
      if (!user) return null;
      user.ageRestricted = true;
      user.ageTier = 'restricted';
      user.updatedAt = new Date().toISOString();
      store.flush();
      return user;
    },
    updatePresence(userId, presence, lastSeenAt = new Date().toISOString()) {
      const user = users.findById(userId);
      if (!user) return null;
      user.presence = presence;
      user.lastSeenAt = lastSeenAt;
      store.flush();
      return user;
    },
    deleteCascade(userId) {
      const user = users.findById(userId);
      if (!user) return null;

      const targets = new Set();
      if (user.email) targets.add(`email:${user.email.toLowerCase()}`);
      if (user.phone) targets.add(`phone:${user.phone}`);

      data.sessions = data.sessions.filter((s) => s.userId !== userId);
      data.auth_otps = data.auth_otps.filter((o) => !targets.has(`${o.channel}:${o.target}`));
      data.friendships = data.friendships.filter((f) => f.userAId !== userId && f.userBId !== userId);
      data.friend_requests = data.friend_requests.filter(
        (r) => r.fromUserId !== userId && r.toUserId !== userId,
      );
      data.mutes = data.mutes.filter((m) => m.userId !== userId && m.targetUserId !== userId);
      data.blocks = data.blocks.filter((b) => b.blockerId !== userId && b.blockedId !== userId);
      data.reports = data.reports.filter(
        (r) => r.reporterId !== userId && r.reportedUserId !== userId,
      );
      data.call_logs = data.call_logs.filter((c) => c.callerId !== userId && c.calleeId !== userId);
      data.activity_events = data.activity_events.filter(
        (e) => e.userId !== userId && e.peerId !== userId,
      );
      for (const item of data.feedback) {
        if (item.userId === userId) {
          item.userId = null;
          if (item.diagnostics && typeof item.diagnostics === 'object') {
            delete item.diagnostics.displayName;
          }
        }
      }
      data.users = data.users.filter((u) => u.id !== userId);
      store.flush();
      return user;
    },
  };

  const otps = {
    create({ channel, target, code, maxAttempts = 5, ttlMs = OTP_TTL_MS }) {
      const now = new Date();
      const nowIso = now.toISOString();

      // Supersede any prior unconsumed OTPs for this channel+target
      for (const row of data.auth_otps) {
        if (row.channel === channel && row.target === target && !row.consumedAt) {
          row.consumedAt = nowIso;
        }
      }

      const salt = generateSalt();
      const otpHash = hashOtp(salt, code);
      const record = {
        id: newId(),
        channel,
        target,
        otpSalt: salt,
        otpHash,
        attempts: 0,
        maxAttempts,
        expiresAt: new Date(now.getTime() + ttlMs).toISOString(),
        consumedAt: null,
        createdAt: nowIso,
      };
      data.auth_otps.push(record);
      store.flush();
      return record;
    },
    findLatest(channel, target) {
      let latest = null;
      for (const row of data.auth_otps) {
        if (row.channel === channel && row.target === target) {
          if (!latest || row.createdAt >= latest.createdAt) {
            latest = row;
          }
        }
      }
      return latest;
    },
    verify(channel, target, code) {
      const record = otps.findLatest(channel, target);
      if (!record) {
        return { ok: false, status: 'missing' };
      }
      if (record.consumedAt) {
        return { ok: false, status: 'consumed' };
      }
      if (new Date(record.expiresAt).getTime() <= Date.now()) {
        return { ok: false, status: 'expired' };
      }
      if (record.attempts >= record.maxAttempts) {
        return { ok: false, status: 'max_attempts' };
      }

      const expectedHash = hashOtp(record.otpSalt, code);
      const valid = timingSafeHexEqual(expectedHash, record.otpHash);
      if (!valid) {
        record.attempts += 1;
        store.flush();
        if (record.attempts >= record.maxAttempts) {
          return { ok: false, status: 'max_attempts', attemptsRemaining: 0 };
        }
        return {
          ok: false,
          status: 'invalid',
          attemptsRemaining: record.maxAttempts - record.attempts,
        };
      }

      record.consumedAt = new Date().toISOString();
      store.flush();
      return { ok: true, record };
    },
  };

  const sessions = {
    create(userId, deviceLabel = null, ttlMs = SESSION_TTL_MS) {
      const now = new Date();
      const nowIso = now.toISOString();
      const rawToken = generateBearerToken();
      const tokenHash = sha256Hex(rawToken);
      const session = {
        id: newId(),
        userId,
        tokenHash,
        deviceLabel: deviceLabel ?? null,
        expiresAt: new Date(now.getTime() + ttlMs).toISOString(),
        revokedAt: null,
        lastUsedAt: nowIso,
        createdAt: nowIso,
      };
      data.sessions.push(session);
      store.flush();
      return { token: rawToken, session };
    },
    findValidByRawToken(rawToken) {
      if (typeof rawToken !== 'string' || rawToken.length < 16) return null;
      const incomingHash = sha256Hex(rawToken);
      const nowMs = Date.now();
      for (const session of data.sessions) {
        if (timingSafeHexEqual(incomingHash, session.tokenHash)) {
          if (session.revokedAt) return null;
          if (new Date(session.expiresAt).getTime() <= nowMs) return null;
          const user = users.findById(session.userId);
          if (!user) return null;
          // Refresh lastUsedAt at most once per minute to limit disk churn
          if (nowMs - new Date(session.lastUsedAt).getTime() > 60_000) {
            session.lastUsedAt = new Date(nowMs).toISOString();
            store.flush();
          }
          return { session, user };
        }
      }
      return null;
    },
    revokeById(sessionId) {
      const session = data.sessions.find((s) => s.id === sessionId);
      if (!session || session.revokedAt) return false;
      session.revokedAt = new Date().toISOString();
      store.flush();
      return true;
    },
    listActiveForUser(userId, nowMs = Date.now()) {
      return data.sessions
        .filter(
          (s) =>
            s.userId === userId &&
            !s.revokedAt &&
            new Date(s.expiresAt).getTime() > nowMs,
        )
        .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
    revokeOwnedById(userId, sessionId, nowMs = Date.now()) {
      const session = data.sessions.find(
        (s) =>
          s.id === sessionId &&
          s.userId === userId &&
          !s.revokedAt &&
          new Date(s.expiresAt).getTime() > nowMs,
      );
      if (!session) return false;
      session.revokedAt = new Date(nowMs).toISOString();
      store.flush();
      return true;
    },
    revokeOtherSessions(userId, keepSessionId, nowMs = Date.now()) {
      const nowIso = new Date(nowMs).toISOString();
      const revokedIds = [];
      for (const s of data.sessions) {
        if (
          s.userId === userId &&
          s.id !== keepSessionId &&
          !s.revokedAt &&
          new Date(s.expiresAt).getTime() > nowMs
        ) {
          s.revokedAt = nowIso;
          revokedIds.push(s.id);
        }
      }
      if (revokedIds.length > 0) store.flush();
      return revokedIds;
    },
  };

  const friendships = {
    areFriends(idA, idB) {
      const [userAId, userBId] = canonicalPair(idA, idB);
      return data.friendships.some((f) => f.userAId === userAId && f.userBId === userBId);
    },
    create(idA, idB, createdAt = new Date().toISOString()) {
      const [userAId, userBId] = canonicalPair(idA, idB);
      const existing = data.friendships.find((f) => f.userAId === userAId && f.userBId === userBId);
      if (existing) return existing;
      const row = { id: newId(), userAId, userBId, createdAt };
      data.friendships.push(row);
      store.flush();
      return row;
    },
    remove(idA, idB) {
      const [userAId, userBId] = canonicalPair(idA, idB);
      const idx = data.friendships.findIndex((f) => f.userAId === userAId && f.userBId === userBId);
      if (idx === -1) return false;
      data.friendships.splice(idx, 1);
      store.flush();
      return true;
    },
    listForUser(userId) {
      const rows = [];
      for (const f of data.friendships) {
        const meta = f.meta && typeof f.meta === 'object' ? f.meta[userId] : null;
        if (f.userAId === userId) {
          rows.push({
            friendId: f.userBId,
            createdAt: f.createdAt,
            isFavorite: Boolean(meta?.isFavorite),
            nickname: meta?.nickname ?? null,
          });
        } else if (f.userBId === userId) {
          rows.push({
            friendId: f.userAId,
            createdAt: f.createdAt,
            isFavorite: Boolean(meta?.isFavorite),
            nickname: meta?.nickname ?? null,
          });
        }
      }
      return rows;
    },
    getMeta(userId, friendId) {
      const [userAId, userBId] = canonicalPair(userId, friendId);
      const row = data.friendships.find((f) => f.userAId === userAId && f.userBId === userBId);
      if (!row) return null;
      const meta = row.meta && typeof row.meta === 'object' ? row.meta[userId] : null;
      return {
        isFavorite: Boolean(meta?.isFavorite),
        nickname: meta?.nickname ?? null,
      };
    },
    updateMeta(userId, friendId, patch) {
      const [userAId, userBId] = canonicalPair(userId, friendId);
      const row = data.friendships.find((f) => f.userAId === userAId && f.userBId === userBId);
      if (!row) return null;
      if (!row.meta || typeof row.meta !== 'object') {
        row.meta = {};
      }
      const existing = row.meta[userId] && typeof row.meta[userId] === 'object'
        ? row.meta[userId]
        : { isFavorite: false, nickname: null };

      if (Object.prototype.hasOwnProperty.call(patch, 'isFavorite')) {
        existing.isFavorite = Boolean(patch.isFavorite);
      }
      if (Object.prototype.hasOwnProperty.call(patch, 'nickname')) {
        existing.nickname = patch.nickname ?? null;
      }
      row.meta[userId] = existing;
      store.flush();
      return {
        isFavorite: Boolean(existing.isFavorite),
        nickname: existing.nickname ?? null,
      };
    },
    listFriendIds(userId) {
      return friendships.listForUser(userId).map((r) => r.friendId);
    },
  };

  const friendRequests = {
    findById(id) {
      return data.friend_requests.find((r) => r.id === id) ?? null;
    },
    findPendingBetween(idA, idB) {
      return (
        data.friend_requests.find(
          (r) =>
            r.status === 'pending' &&
            ((r.fromUserId === idA && r.toUserId === idB) ||
              (r.fromUserId === idB && r.toUserId === idA)),
        ) ?? null
      );
    },
    create(fromUserId, toUserId, createdAt = new Date().toISOString()) {
      const row = {
        id: newId(),
        fromUserId,
        toUserId,
        status: 'pending',
        createdAt,
        respondedAt: null,
      };
      data.friend_requests.push(row);
      store.flush();
      return row;
    },
    respond(id, status) {
      const row = friendRequests.findById(id);
      if (!row) return null;
      row.status = status;
      row.respondedAt = new Date().toISOString();
      store.flush();
      return row;
    },
    cancelPendingBetween(idA, idB) {
      const nowIso = new Date().toISOString();
      let changed = false;
      for (const r of data.friend_requests) {
        const matches =
          (r.fromUserId === idA && r.toUserId === idB) ||
          (r.fromUserId === idB && r.toUserId === idA);
        if (matches && r.status === 'pending') {
          r.status = 'cancelled';
          r.respondedAt = nowIso;
          changed = true;
        }
      }
      if (changed) store.flush();
      return changed;
    },
    listIncoming(userId) {
      return data.friend_requests
        .filter((r) => r.toUserId === userId && r.status === 'pending')
        .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
    listOutgoing(userId) {
      return data.friend_requests
        .filter((r) => r.fromUserId === userId && r.status === 'pending')
        .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
  };

  const mutes = {
    getGlobal(userId) {
      if (pruneExpiredMutes()) store.flush();
      const row = data.mutes.find((m) => m.userId === userId && m.targetUserId === null) ?? null;
      if (!row) return { active: false, expiresAt: null };
      return { active: true, expiresAt: row.expiresAt ?? null };
    },
    getFriendMute(userId, friendId) {
      if (pruneExpiredMutes()) store.flush();
      return (
        data.mutes.find((m) => m.userId === userId && m.targetUserId === friendId) ?? null
      );
    },
    listForUser(userId) {
      if (pruneExpiredMutes()) store.flush();
      const globalRow =
        data.mutes.find((m) => m.userId === userId && m.targetUserId === null) ?? null;
      const friends = data.mutes
        .filter((m) => m.userId === userId && m.targetUserId !== null)
        .map((m) => ({
          friendId: m.targetUserId,
          expiresAt: m.expiresAt ?? null,
        }));
      return {
        global: globalRow
          ? { active: true, expiresAt: globalRow.expiresAt ?? null }
          : { active: false, expiresAt: null },
        friends,
        quietHours: users.getQuietHours(userId),
      };
    },
    setMute(userId, targetUserId, expiresAt) {
      pruneExpiredMutes();
      const nowIso = new Date().toISOString();
      const existing = data.mutes.find(
        (m) => m.userId === userId && m.targetUserId === targetUserId,
      );
      if (existing) {
        existing.expiresAt = expiresAt ?? null;
        existing.updatedAt = nowIso;
        store.flush();
        return existing;
      }
      const row = {
        id: newId(),
        userId,
        targetUserId: targetUserId ?? null,
        expiresAt: expiresAt ?? null,
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      data.mutes.push(row);
      store.flush();
      return row;
    },
    clearMute(userId, targetUserId) {
      pruneExpiredMutes();
      const idx = data.mutes.findIndex(
        (m) => m.userId === userId && m.targetUserId === targetUserId,
      );
      if (idx === -1) return false;
      data.mutes.splice(idx, 1);
      store.flush();
      return true;
    },
    isMutedForSender(recipientId, senderId, nowMs = Date.now()) {
      if (pruneExpiredMutes(nowMs)) store.flush();
      const globalRow = data.mutes.find(
        (m) => m.userId === recipientId && m.targetUserId === null,
      );
      if (globalRow) {
        return { muted: true, scope: 'global', expiresAt: globalRow.expiresAt ?? null };
      }
      const friendRow = data.mutes.find(
        (m) => m.userId === recipientId && m.targetUserId === senderId,
      );
      if (friendRow) {
        return { muted: true, scope: 'friend', expiresAt: friendRow.expiresAt ?? null };
      }
      const quietHours = users.getQuietHours(recipientId);
      if (isInQuietHours(quietHours, nowMs)) {
        return { muted: true, scope: 'quiet_hours', expiresAt: null };
      }
      return { muted: false, scope: null, expiresAt: null };
    },
  };

  const blocks = {
    isBlockedEitherWay(idA, idB) {
      return data.blocks.some(
        (b) =>
          (b.blockerId === idA && b.blockedId === idB) ||
          (b.blockerId === idB && b.blockedId === idA),
      );
    },
    listForUser(blockerId) {
      return data.blocks
        .filter((b) => b.blockerId === blockerId)
        .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
    block(blockerId, blockedId) {
      const existing = data.blocks.find(
        (b) => b.blockerId === blockerId && b.blockedId === blockedId,
      );
      if (!existing) {
        data.blocks.push({
          id: newId(),
          blockerId,
          blockedId,
          createdAt: new Date().toISOString(),
        });
      }
      // Remove friendship and cancel any pending requests
      const [userAId, userBId] = canonicalPair(blockerId, blockedId);
      data.friendships = data.friendships.filter(
        (f) => !(f.userAId === userAId && f.userBId === userBId),
      );
      const nowIso = new Date().toISOString();
      for (const r of data.friend_requests) {
        const matches =
          (r.fromUserId === blockerId && r.toUserId === blockedId) ||
          (r.fromUserId === blockedId && r.toUserId === blockerId);
        if (matches && r.status === 'pending') {
          r.status = 'cancelled';
          r.respondedAt = nowIso;
        }
      }
      // Clear mutes between pair since they are no longer friends
      data.mutes = data.mutes.filter(
        (m) =>
          !(
            (m.userId === blockerId && m.targetUserId === blockedId) ||
            (m.userId === blockedId && m.targetUserId === blockerId)
          ),
      );
      store.flush();
      return true;
    },
    unblock(blockerId, blockedId) {
      const idx = data.blocks.findIndex(
        (b) => b.blockerId === blockerId && b.blockedId === blockedId,
      );
      if (idx === -1) return false;
      data.blocks.splice(idx, 1);
      store.flush();
      return true;
    },
  };

  const reports = {
    create({ reporterId, reportedUserId, reason, details = null }) {
      const row = {
        id: newId(),
        reporterId,
        reportedUserId,
        reason,
        details,
        status: 'open',
        createdAt: new Date().toISOString(),
      };
      data.reports.push(row);
      store.flush();
      return row;
    },
    listByReporter(reporterId) {
      return data.reports
        .filter((r) => r.reporterId === reporterId)
        .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
  };

  const feedback = {
    create({ userId, topic, message, includeDiagnostics, diagnostics = null }) {
      const row = {
        id: newId(),
        userId,
        topic,
        message,
        includeDiagnostics: Boolean(includeDiagnostics),
        diagnostics: includeDiagnostics ? diagnostics : null,
        createdAt: new Date().toISOString(),
      };
      data.feedback.push(row);
      store.flush();
      return row;
    },
    listByUser(userId) {
      return data.feedback
        .filter((f) => f.userId === userId)
        .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
  };

  const activity = {
    record({
      userId,
      peerId,
      type,
      direction = null,
      durationSec = null,
      emoji = null,
      callId = null,
      createdAt = new Date().toISOString(),
    }) {
      if (!ALLOWED_ACTIVITY_TYPES.includes(type)) return null;
      const row = {
        id: newId(),
        userId,
        peerId,
        type,
        direction,
        durationSec: typeof durationSec === 'number' && Number.isFinite(durationSec)
          ? Math.max(0, Math.round(durationSec))
          : null,
        emoji: emoji ?? null,
        callId: callId ?? null,
        createdAt,
      };
      data.activity_events.push(row);
      pruneActivityEvents(Date.now(), [userId]);
      store.flush();
      return row;
    },
    recordPair({
      fromUserId,
      toUserId,
      type,
      durationSec = null,
      emoji = null,
      callId = null,
      createdAt = new Date().toISOString(),
    }) {
      if (!ALLOWED_ACTIVITY_TYPES.includes(type)) return [];
      const sanitizedDuration =
        typeof durationSec === 'number' && Number.isFinite(durationSec)
          ? Math.max(0, Math.round(durationSec))
          : null;
      const outRow = {
        id: newId(),
        userId: fromUserId,
        peerId: toUserId,
        type,
        direction: type === 'friend_accepted' ? 'mutual' : 'outgoing',
        durationSec: sanitizedDuration,
        emoji: emoji ?? null,
        callId: callId ?? null,
        createdAt,
      };
      const inRow = {
        id: newId(),
        userId: toUserId,
        peerId: fromUserId,
        type,
        direction: type === 'friend_accepted' ? 'mutual' : 'incoming',
        durationSec: sanitizedDuration,
        emoji: emoji ?? null,
        callId: callId ?? null,
        createdAt,
      };
      data.activity_events.push(outRow, inRow);
      pruneActivityEvents(Date.now(), [fromUserId, toUserId]);
      store.flush();
      return [outRow, inRow];
    },
    listForUser(userId, { filter = 'all', limit = 50 } = {}) {
      if (pruneActivityEvents(Date.now(), [userId])) store.flush();
      const filtered = data.activity_events.filter((ev) => {
        if (ev.userId !== userId) return false;
        if (filter === 'missed') return ev.type === 'call_missed';
        if (filter === 'calls') return ev.type === 'call_missed' || ev.type === 'call_completed';
        return true;
      });
      filtered.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
      const slice = filtered.slice(0, limit);
      return slice.map((ev) => {
        const peer = users.findById(ev.peerId);
        return {
          id: ev.id,
          type: ev.type,
          direction: ev.direction ?? null,
          durationSec: ev.durationSec ?? null,
          emoji: ev.emoji ?? null,
          callId: ev.callId ?? null,
          createdAt: ev.createdAt,
          peerId: ev.peerId,
          peerName: peer?.displayName ?? 'Deleted user',
          peerPin: peer?.pin ?? null,
          peerUsername: peer?.username ?? null,
          peerEmoji: peer?.avatarEmoji ?? peer?.avatarPreset ?? null,
        };
      });
    },
  };

  const callLogs = {
    findByCallId(callId) {
      return data.call_logs.find((c) => c.callId === callId) ?? null;
    },
    create({ callId = newId(), type, callerId, calleeId, status, startedAt = new Date().toISOString() }) {
      const existing = callLogs.findByCallId(callId);
      if (existing) return existing;
      const row = {
        id: newId(),
        callId,
        type,
        callerId,
        calleeId,
        status,
        startedAt,
        acceptedAt: null,
        endedAt: null,
        durationMs: null,
        endReason: null,
      };
      data.call_logs.push(row);
      store.flush();
      return row;
    },
    markAccepted(callId, acceptedAt = new Date().toISOString()) {
      const row = callLogs.findByCallId(callId);
      if (!row) return null;
      row.status = 'active';
      row.acceptedAt = acceptedAt;
      store.flush();
      return row;
    },
    markEnded(callId, status, endReason, endedAt = new Date().toISOString()) {
      const row = callLogs.findByCallId(callId);
      if (!row) return null;
      row.status = status;
      row.endReason = endReason;
      row.endedAt = endedAt;
      const refStart = row.acceptedAt ?? row.startedAt;
      row.durationMs = Math.max(0, new Date(endedAt).getTime() - new Date(refStart).getTime());
      store.flush();
      return row;
    },
    findActiveCallsForUser(userId) {
      return data.call_logs.filter(
        (c) =>
          c.type === 'live_call' &&
          (c.status === 'invited' || c.status === 'active') &&
          (c.callerId === userId || c.calleeId === userId),
      );
    },
    findActiveCallsBetween(idA, idB) {
      return data.call_logs.filter(
        (c) =>
          c.type === 'live_call' &&
          (c.status === 'invited' || c.status === 'active') &&
          ((c.callerId === idA && c.calleeId === idB) ||
            (c.callerId === idB && c.calleeId === idA)),
      );
    },
  };

  function prune({
    nowMs = Date.now(),
    maxCallLogs = 1000,
    callLogRetentionMs = 30 * 24 * 60 * 60 * 1000,
  } = {}) {
    let changed = false;

    const beforeOtps = data.auth_otps.length;
    data.auth_otps = data.auth_otps.filter((o) => {
      const expMs = new Date(o.expiresAt).getTime();
      if (Number.isNaN(expMs) || expMs <= nowMs) return false;
      if (o.consumedAt) {
        const consumedMs = new Date(o.consumedAt).getTime();
        if (Number.isNaN(consumedMs) || nowMs - consumedMs >= OTP_TTL_MS) return false;
      }
      return true;
    });
    if (data.auth_otps.length !== beforeOtps) changed = true;

    const beforeSessions = data.sessions.length;
    data.sessions = data.sessions.filter((s) => {
      if (s.revokedAt) return false;
      const expMs = new Date(s.expiresAt).getTime();
      return !Number.isNaN(expMs) && expMs > nowMs;
    });
    if (data.sessions.length !== beforeSessions) changed = true;

    if (pruneExpiredMutes(nowMs)) changed = true;

    const beforeCalls = data.call_logs.length;
    const activeLogs = [];
    const historicalLogs = [];
    for (const c of data.call_logs) {
      if (c.status === 'invited' || c.status === 'active') {
        activeLogs.push(c);
        continue;
      }
      const refMs = new Date(c.endedAt ?? c.startedAt).getTime();
      if (!Number.isNaN(refMs) && nowMs - refMs <= callLogRetentionMs) {
        historicalLogs.push(c);
      }
    }
    const maxHistorical = Math.max(0, maxCallLogs - activeLogs.length);
    const trimmedHistorical =
      historicalLogs.length > maxHistorical
        ? historicalLogs.slice(historicalLogs.length - maxHistorical)
        : historicalLogs;
    if (activeLogs.length + trimmedHistorical.length !== beforeCalls) {
      data.call_logs = [...trimmedHistorical, ...activeLogs];
      changed = true;
    }

    const beforeActivity = data.activity_events.length;
    if (pruneActivityEvents(nowMs)) changed = true;

    if (changed) store.flush();
    return {
      changed,
      prunedOtps: beforeOtps - data.auth_otps.length,
      prunedSessions: beforeSessions - data.sessions.length,
      prunedCallLogs: beforeCalls - data.call_logs.length,
      prunedActivityEvents: beforeActivity - data.activity_events.length,
    };
  }

  return {
    users,
    otps,
    sessions,
    friendships,
    friendRequests,
    mutes,
    blocks,
    reports,
    feedback,
    callLogs,
    activity,
    prune,
    getRelationship(viewerId, targetId) {
      if (viewerId === targetId) return 'self';
      if (friendships.areFriends(viewerId, targetId)) return 'friend';
      const pending = friendRequests.findPendingBetween(viewerId, targetId);
      if (pending) {
        return pending.fromUserId === viewerId ? 'outgoing_pending' : 'incoming_pending';
      }
      return 'none';
    },
    getVisibleFriends(userId, getLivePresence = null) {
      const list = friendships.listForUser(userId);
      const priority = { online: 0, in_call: 1, dnd: 2, offline: 3 };
      const mapped = [];

      for (const rel of list) {
        if (blocks.isBlockedEitherWay(userId, rel.friendId)) continue;
        const friend = users.findById(rel.friendId);
        if (!friend) continue;

        const myMute = mutes.getFriendMute(userId, friend.id);
        const friendMutedMe = mutes.isMutedForSender(friend.id, userId);
        const presence = getLivePresence ? getLivePresence(friend) : friend.presence;

        mapped.push({
          ...sanitizePublicUser(friend),
          presence,
          lastSeenAt: friend.lastSeenAt,
          isMutedByMe: Boolean(myMute),
          muteExpiresAt: myMute ? myMute.expiresAt ?? null : null,
          isMutedByFriend: friendMutedMe.muted,
          isFavorite: Boolean(rel.isFavorite),
          nickname: rel.nickname ?? null,
          friendshipCreatedAt: rel.createdAt,
        });
      }

      mapped.sort((a, b) => {
        if (a.isFavorite !== b.isFavorite) return a.isFavorite ? -1 : 1;
        const pDiff = (priority[a.presence] ?? 3) - (priority[b.presence] ?? 3);
        if (pDiff !== 0) return pDiff;
        return a.displayName.localeCompare(b.displayName, 'en', { sensitivity: 'base' });
      });

      return mapped;
    },
  };
}
