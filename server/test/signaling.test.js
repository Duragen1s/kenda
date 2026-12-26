import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { after, before, describe, it } from 'node:test';
import { io as createClient } from 'socket.io-client';
import { createServer } from '../src/index.js';

function waitForEvent(socket, event, timeoutMs = 3000) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      socket.off(event, onEvent);
      reject(new Error(`timed out waiting for event "${event}"`));
    }, timeoutMs);
    const onEvent = (payload) => {
      clearTimeout(timer);
      resolve(payload);
    };
    socket.once(event, onEvent);
  });
}

function connectSocket(baseUrl, options) {
  return new Promise((resolve, reject) => {
    const socket = createClient(baseUrl, {
      transports: ['websocket'],
      reconnection: false,
      timeout: 3000,
      ...options,
    });
    const cleanup = () => {
      socket.off('connect', onConnect);
      socket.off('connect_error', onError);
    };
    const onConnect = () => {
      cleanup();
      resolve(socket);
    };
    const onError = (err) => {
      cleanup();
      socket.close();
      reject(err);
    };
    socket.once('connect', onConnect);
    socket.once('connect_error', onError);
  });
}

function emitAck(socket, event, payload) {
  return new Promise((resolve) => {
    socket.emit(event, payload, (response) => resolve(response));
  });
}

async function apiJson(baseUrl, method, route, { token, body } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const res = await fetch(`${baseUrl}${route}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, json: await res.json() };
}

describe('KENDA Socket.IO WebRTC Signaling', () => {
  let dir;
  let instance;
  let baseUrl;
  let kunjila;
  let devi;
  let dev;
  let maya;

  before(async () => {
    dir = fs.mkdtempSync(path.join(os.tmpdir(), 'kenda-sig-test-'));
    instance = createServer({
      dataFile: path.join(dir, 'kenda.db.json'),
      port: 0,
      host: '127.0.0.1',
      env: {
        NODE_ENV: 'development',
        DEV_RETURN_OTP: 'true',
        ENABLE_DEMO_OAUTH: 'true',
        SEED_DEMO_DATA: 'true',
      },
    });
    const addr = await instance.listen(0, '127.0.0.1');
    baseUrl = `http://127.0.0.1:${addr.port}`;

    kunjila = (
      await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
        body: { provider: 'google', email: 'kunjila@kenda.local' },
      })
    ).json;
    devi = (
      await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
        body: { provider: 'google', email: 'devi@kenda.local' },
      })
    ).json;
    dev = (
      await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
        body: { provider: 'google', email: 'dev@kenda.local' },
      })
    ).json;
    maya = (
      await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
        body: { provider: 'google', email: 'maya@kenda.local' },
      })
    ).json;
  });

  after(async () => {
    await instance.close();
    fs.rmSync(dir, { recursive: true, force: true });
  });

  it('rejects unauthenticated and invalid token Socket.IO handshakes', async () => {
    await assert.rejects(() => connectSocket(baseUrl, {}), /UNAUTHORIZED/);
    await assert.rejects(
      () => connectSocket(baseUrl, { auth: { token: 'invalid-token-1234567890' } }),
      /UNAUTHORIZED/,
    );
  });

  it('relays presence:update, ptt:*, call:*, and webrtc:* between accepted friends', async () => {
    const kSocket = await connectSocket(baseUrl, { auth: { token: kunjila.token } });
    const dPresencePromise = waitForEvent(kSocket, 'presence:update');
    // Also test Authorization header handshake support
    const dSocket = await connectSocket(baseUrl, {
      extraHeaders: { Authorization: `Bearer ${devi.token}` },
    });

    try {
      const onlineEvent = await dPresencePromise;
      assert.equal(onlineEvent.userId, devi.user.id);
      assert.equal(onlineEvent.status, 'online');

      // Manual presence update
      const pUpdatePromise = waitForEvent(dSocket, 'presence:update');
      const pAck = await emitAck(kSocket, 'presence:update', { status: 'in_call' });
      assert.equal(pAck.ok, true);
      assert.equal(pAck.status, 'in_call');
      const pEvent = await pUpdatePromise;
      assert.equal(pEvent.status, 'in_call');

      // PTT start & stop
      const pttStartPromise = waitForEvent(dSocket, 'ptt:start');
      const pttStartAck = await emitAck(kSocket, 'ptt:start', { toUserId: devi.user.id });
      assert.equal(pttStartAck.ok, true);
      assert.equal(pttStartAck.delivered, true);
      assert.equal(pttStartAck.muted, false);
      const pttStarted = await pttStartPromise;
      assert.equal(pttStarted.sessionId, pttStartAck.sessionId);
      assert.equal(pttStarted.fromUserId, kunjila.user.id);
      assert.equal(pttStarted.fromDisplayName, 'Kunjila');

      const pttStopPromise = waitForEvent(dSocket, 'ptt:stop');
      const pttStopAck = await emitAck(kSocket, 'ptt:stop', {
        toUserId: devi.user.id,
        sessionId: pttStartAck.sessionId,
      });
      assert.equal(pttStopAck.ok, true);
      const pttStopped = await pttStopPromise;
      assert.equal(pttStopped.sessionId, pttStartAck.sessionId);

      // Call invite -> accept -> WebRTC offer/answer/ice -> end
      const invitePromise = waitForEvent(dSocket, 'call:invite');
      const inviteAck = await emitAck(kSocket, 'call:invite', { toUserId: devi.user.id });
      assert.equal(inviteAck.ok, true);
      assert.equal(inviteAck.delivered, true);
      const invite = await invitePromise;
      assert.equal(invite.callId, inviteAck.callId);
      assert.equal(invite.fromDisplayName, 'Kunjila');
      assert.ok(Array.isArray(invite.iceServers));
      assert.ok(invite.iceServers.length >= 2);

      const acceptPromise = waitForEvent(kSocket, 'call:accept');
      const acceptAck = await emitAck(dSocket, 'call:accept', {
        callId: invite.callId,
        toUserId: kunjila.user.id,
      });
      assert.equal(acceptAck.ok, true);
      const accepted = await acceptPromise;
      assert.equal(accepted.callId, invite.callId);
      assert.ok(Array.isArray(accepted.iceServers));

      const offerPromise = waitForEvent(dSocket, 'webrtc:offer');
      const offerAck = await emitAck(kSocket, 'webrtc:offer', {
        callId: invite.callId,
        toUserId: devi.user.id,
        sdp: { type: 'offer', sdp: 'v=0 mock-offer' },
      });
      assert.equal(offerAck.ok, true);
      const offer = await offerPromise;
      assert.equal(offer.fromUserId, kunjila.user.id);
      assert.equal(offer.sdp.type, 'offer');

      const answerPromise = waitForEvent(kSocket, 'webrtc:answer');
      const answerAck = await emitAck(dSocket, 'webrtc:answer', {
        callId: invite.callId,
        toUserId: kunjila.user.id,
        sdp: { type: 'answer', sdp: 'v=0 mock-answer' },
      });
      assert.equal(answerAck.ok, true);
      const answer = await answerPromise;
      assert.equal(answer.fromUserId, devi.user.id);
      assert.equal(answer.sdp.type, 'answer');

      const icePromise = waitForEvent(dSocket, 'webrtc:ice');
      const iceAck = await emitAck(kSocket, 'webrtc:ice', {
        callId: invite.callId,
        toUserId: devi.user.id,
        candidate: { candidate: 'candidate:1 1 UDP 2122252543 127.0.0.1 54321 typ host' },
      });
      assert.equal(iceAck.ok, true);
      const ice = await icePromise;
      assert.equal(ice.fromUserId, kunjila.user.id);
      assert.ok(ice.candidate.candidate);

      const endPromise = waitForEvent(dSocket, 'call:end');
      const endAck = await emitAck(kSocket, 'call:end', {
        callId: invite.callId,
        toUserId: devi.user.id,
      });
      assert.equal(endAck.ok, true);
      const ended = await endPromise;
      assert.equal(ended.callId, invite.callId);
      assert.equal(ended.reason, 'caller_end');

      // Call decline flow
      const inv2Promise = waitForEvent(dSocket, 'call:invite');
      const inv2Ack = await emitAck(kSocket, 'call:invite', { toUserId: devi.user.id });
      await inv2Promise;
      const decPromise = waitForEvent(kSocket, 'call:decline');
      const decAck = await emitAck(dSocket, 'call:decline', {
        callId: inv2Ack.callId,
        toUserId: kunjila.user.id,
      });
      assert.equal(decAck.ok, true);
      const dec = await decPromise;
      assert.equal(dec.callId, inv2Ack.callId);

      // Call ghost flow
      const inv3Promise = waitForEvent(dSocket, 'call:invite');
      const inv3Ack = await emitAck(kSocket, 'call:invite', { toUserId: devi.user.id });
      await inv3Promise;
      const ghostPromise = waitForEvent(kSocket, 'call:ghost');
      const ghostAck = await emitAck(dSocket, 'call:ghost', {
        callId: inv3Ack.callId,
        toUserId: kunjila.user.id,
      });
      assert.equal(ghostAck.ok, true);
      const ghost = await ghostPromise;
      assert.equal(ghost.callId, inv3Ack.callId);
    } finally {
      kSocket.close();
      dSocket.close();
    }
  });

  it('rejects signaling between non-friends and suppresses muted/DND targets', async () => {
    const kSocket = await connectSocket(baseUrl, { auth: { token: kunjila.token } });
    const dSocket = await connectSocket(baseUrl, { auth: { token: devi.token } });
    const mSocket = await connectSocket(baseUrl, { auth: { token: maya.token } });

    try {
      // Kunjila & Maya are NOT friends -> FORBIDDEN_PEER
      const pttBlocked = await emitAck(kSocket, 'ptt:start', { toUserId: maya.user.id });
      assert.equal(pttBlocked.ok, false);
      assert.equal(pttBlocked.error.code, 'FORBIDDEN_PEER');

      const offerBlocked = await emitAck(kSocket, 'webrtc:offer', {
        callId: 'fake-call',
        toUserId: maya.user.id,
        sdp: { type: 'offer', sdp: 'v=0' },
      });
      assert.equal(offerBlocked.ok, false);
      assert.equal(offerBlocked.error.code, 'FORBIDDEN_PEER');

      // Devi sets global DND via REST -> emits presence:update 'dnd' to Kunjila & mute:updated to Devi
      const dndPresence = waitForEvent(kSocket, 'presence:update');
      const muteUpdated = waitForEvent(dSocket, 'mute:updated');
      const muteRes = await apiJson(baseUrl, 'PUT', '/api/mutes', {
        token: devi.token,
        body: { scope: 'global', durationMinutes: 60 },
      });
      assert.equal(muteRes.status, 200);
      const presencePayload = await dndPresence;
      assert.equal(presencePayload.userId, devi.user.id);
      assert.equal(presencePayload.status, 'dnd');
      const mutePayload = await muteUpdated;
      assert.equal(mutePayload.active, true);
      assert.equal(mutePayload.scope, 'global');

      // Track whether Devi receives any suppressed PTT or call:invite
      let deviHeardAnything = false;
      dSocket.on('ptt:start', () => {
        deviHeardAnything = true;
      });
      dSocket.on('call:invite', () => {
        deviHeardAnything = true;
      });

      const suppressedPtt = await emitAck(kSocket, 'ptt:start', { toUserId: devi.user.id });
      assert.equal(suppressedPtt.ok, true);
      assert.equal(suppressedPtt.delivered, false);
      assert.equal(suppressedPtt.muted, true);
      assert.equal(suppressedPtt.recipientStatus, 'dnd');

      const suppressedCall = await emitAck(kSocket, 'call:invite', { toUserId: devi.user.id });
      assert.equal(suppressedCall.ok, true);
      assert.equal(suppressedCall.delivered, false);
      assert.equal(suppressedCall.muted, true);
      assert.equal(suppressedCall.recipientStatus, 'dnd');

      await new Promise((r) => setTimeout(r, 120));
      assert.equal(deviHeardAnything, false);

      // Clear global mute
      await apiJson(baseUrl, 'DELETE', '/api/mutes/global', { token: devi.token });

      // Friend request & accept over Socket.IO
      const reqEventPromise = waitForEvent(mSocket, 'friend:request');
      const reqRes = await apiJson(baseUrl, 'POST', '/api/requests', {
        token: kunjila.token,
        body: { pin: 'M5Y-3N8' },
      });
      assert.equal(reqRes.status, 201);
      const reqEvent = await reqEventPromise;
      assert.equal(reqEvent.request.fromUser.pin, 'K9X-4M2');

      const acceptedEventPromise = waitForEvent(kSocket, 'friend:accepted');
      const accRes = await apiJson(baseUrl, 'POST', `/api/requests/${reqRes.json.request.id}/accept`, {
        token: maya.token,
      });
      assert.equal(accRes.status, 200);
      const acceptedEvent = await acceptedEventPromise;
      assert.equal(acceptedEvent.friend.pin, 'M5Y-3N8');

      // Block Maya -> signaling immediately rejected again
      await apiJson(baseUrl, 'POST', `/api/blocks/${maya.user.id}`, { token: kunjila.token });
      const afterBlock = await emitAck(kSocket, 'ptt:start', { toUserId: maya.user.id });
      assert.equal(afterBlock.ok, false);
      assert.equal(afterBlock.error.code, 'FORBIDDEN_PEER');
    } finally {
      kSocket.close();
      dSocket.close();
      mSocket.close();
    }
  });

  it('disconnects active Socket.IO session on logout', async () => {
    const tempUser = (
      await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
        body: { provider: 'apple', email: 'socklogout@example.com', displayName: 'SockOut' },
      })
    ).json;
    const sock = await connectSocket(baseUrl, { auth: { token: tempUser.token } });
    const disconnected = waitForEvent(sock, 'disconnect');
    await apiJson(baseUrl, 'POST', '/api/auth/logout', { token: tempUser.token });
    await disconnected;
    assert.equal(sock.connected, false);
    sock.close();
  });

  it('assigns server-generated CSPRNG IDs, blocks IDOR on call:end/ptt:stop, validates SDP/ICE and decline/ghost', async () => {
    const kSocket = await connectSocket(baseUrl, { auth: { token: kunjila.token } });
    const dSocket = await connectSocket(baseUrl, { auth: { token: devi.token } });
    const devSocket = await connectSocket(baseUrl, { auth: { token: dev.token } });

    try {
      // Caller-supplied sessionId is ignored on ptt:start
      const pttStartPromise = waitForEvent(dSocket, 'ptt:start');
      const pttStartAck = await emitAck(kSocket, 'ptt:start', {
        toUserId: devi.user.id,
        sessionId: 'attacker-supplied-ptt-id',
      });
      assert.equal(pttStartAck.ok, true);
      assert.notEqual(pttStartAck.sessionId, 'attacker-supplied-ptt-id');
      assert.match(pttStartAck.sessionId, /^[0-9a-f-]{36}$/i);
      const pttStarted = await pttStartPromise;
      assert.equal(pttStarted.sessionId, pttStartAck.sessionId);

      // Third-party friend (Dev) cannot stop Kunjila<->Devi PTT session
      let spuriousPttStop = false;
      kSocket.on('ptt:stop', () => {
        spuriousPttStop = true;
      });
      const idorPtt = await emitAck(devSocket, 'ptt:stop', {
        toUserId: kunjila.user.id,
        sessionId: pttStartAck.sessionId,
      });
      assert.equal(idorPtt.ok, false);
      assert.equal(idorPtt.error.code, 'FORBIDDEN_PEER');
      await new Promise((r) => setTimeout(r, 60));
      assert.equal(spuriousPttStop, false);

      // Legitimate stop works; second stop fails without emitting
      const legPttStop = waitForEvent(dSocket, 'ptt:stop');
      const stopAck = await emitAck(kSocket, 'ptt:stop', {
        toUserId: devi.user.id,
        sessionId: pttStartAck.sessionId,
      });
      assert.equal(stopAck.ok, true);
      await legPttStop;

      const repeatStop = await emitAck(kSocket, 'ptt:stop', {
        toUserId: devi.user.id,
        sessionId: pttStartAck.sessionId,
      });
      assert.equal(repeatStop.ok, false);
      assert.equal(repeatStop.error.code, 'CALL_NOT_FOUND');

      // Caller-supplied callId is ignored on call:invite
      const invitePromise = waitForEvent(dSocket, 'call:invite');
      const inviteAck = await emitAck(kSocket, 'call:invite', {
        toUserId: devi.user.id,
        callId: 'attacker-supplied-call-id',
      });
      assert.equal(inviteAck.ok, true);
      assert.notEqual(inviteAck.callId, 'attacker-supplied-call-id');
      assert.match(inviteAck.callId, /^[0-9a-f-]{36}$/i);
      const invite = await invitePromise;
      assert.equal(invite.callId, inviteAck.callId);

      // Third-party friend (Dev) cannot end Kunjila<->Devi call
      let spuriousCallEnd = false;
      kSocket.on('call:end', () => {
        spuriousCallEnd = true;
      });
      const idorEnd = await emitAck(devSocket, 'call:end', {
        toUserId: kunjila.user.id,
        callId: invite.callId,
      });
      assert.equal(idorEnd.ok, false);
      assert.equal(idorEnd.error.code, 'FORBIDDEN_PEER');
      await new Promise((r) => setTimeout(r, 60));
      assert.equal(spuriousCallEnd, false);
      assert.equal(instance.repos.callLogs.findByCallId(invite.callId).status, 'invited');

      // Invalid SDP & non-existent callId rejected
      const badSdp = await emitAck(kSocket, 'webrtc:offer', {
        callId: invite.callId,
        toUserId: devi.user.id,
        sdp: { type: 'bogus', sdp: 'v=0' },
      });
      assert.equal(badSdp.ok, false);
      assert.equal(badSdp.error.code, 'VALIDATION_ERROR');

      const missingOffer = await emitAck(kSocket, 'webrtc:offer', {
        callId: '00000000-0000-4000-8000-999999999999',
        toUserId: devi.user.id,
        sdp: { type: 'offer', sdp: 'v=0' },
      });
      assert.equal(missingOffer.ok, false);
      assert.equal(missingOffer.error.code, 'CALL_NOT_FOUND');

      // Decline / ghost on non-existent callId rejected without emitting
      let spuriousDecline = false;
      let spuriousGhost = false;
      dSocket.on('call:decline', () => {
        spuriousDecline = true;
      });
      dSocket.on('call:ghost', () => {
        spuriousGhost = true;
      });
      const badDecline = await emitAck(kSocket, 'call:decline', {
        callId: '00000000-0000-4000-8000-888888888888',
        toUserId: devi.user.id,
      });
      assert.equal(badDecline.ok, false);
      assert.equal(badDecline.error.code, 'CALL_NOT_FOUND');

      const badGhost = await emitAck(kSocket, 'call:ghost', {
        callId: '00000000-0000-4000-8000-777777777777',
        toUserId: devi.user.id,
      });
      assert.equal(badGhost.ok, false);
      assert.equal(badGhost.error.code, 'CALL_NOT_FOUND');
      await new Promise((r) => setTimeout(r, 60));
      assert.equal(spuriousDecline, false);
      assert.equal(spuriousGhost, false);

      // Clean up invite call
      await emitAck(kSocket, 'call:end', { callId: invite.callId, toUserId: devi.user.id });

      // Blocking a friend ends an active call and emits call:end to both users
      const blockInvPromise = waitForEvent(devSocket, 'call:invite');
      const blockInvAck = await emitAck(kSocket, 'call:invite', { toUserId: dev.user.id });
      assert.equal(blockInvAck.ok, true);
      await blockInvPromise;

      const blockAccPromise = waitForEvent(kSocket, 'call:accept');
      await emitAck(devSocket, 'call:accept', {
        callId: blockInvAck.callId,
        toUserId: kunjila.user.id,
      });
      await blockAccPromise;

      const kEndPromise = waitForEvent(kSocket, 'call:end');
      const devEndPromise = waitForEvent(devSocket, 'call:end');
      const blockRes = await apiJson(baseUrl, 'POST', `/api/blocks/${dev.user.id}`, {
        token: kunjila.token,
      });
      assert.equal(blockRes.status, 201);

      const [kEnd, devEnd] = await Promise.all([kEndPromise, devEndPromise]);
      assert.equal(kEnd.callId, blockInvAck.callId);
      assert.equal(kEnd.reason, 'blocked');
      assert.equal(devEnd.callId, blockInvAck.callId);
      assert.equal(devEnd.reason, 'blocked');
      assert.equal(instance.repos.callLogs.findByCallId(blockInvAck.callId).endReason, 'blocked');
    } finally {
      kSocket.close();
      dSocket.close();
      devSocket.close();
    }
  });

  it('relays ping:emoji, enforces allowlist/friendship/mutes, logs metadata-only activity, and disconnects remotely revoked sessions', async () => {
    const kSocket = await connectSocket(baseUrl, { auth: { token: kunjila.token } });
    const dSocket = await connectSocket(baseUrl, { auth: { token: devi.token } });
    const mSocket = await connectSocket(baseUrl, { auth: { token: maya.token } });

    try {
      // Valid emoji ping relayed to friend
      const emojiPromise = waitForEvent(dSocket, 'ping:emoji');
      const emojiAck = await emitAck(kSocket, 'ping:emoji', {
        toUserId: devi.user.id,
        emoji: '⚡',
      });
      assert.equal(emojiAck.ok, true);
      assert.equal(emojiAck.delivered, true);
      assert.equal(emojiAck.emoji, '⚡');
      const received = await emojiPromise;
      assert.equal(received.fromUserId, kunjila.user.id);
      assert.equal(received.fromUsername, 'kunjila');
      assert.equal(received.emoji, '⚡');

      // Disallowed emoji rejected
      const badEmoji = await emitAck(kSocket, 'ping:emoji', {
        toUserId: devi.user.id,
        emoji: '💀',
      });
      assert.equal(badEmoji.ok, false);
      assert.equal(badEmoji.error.code, 'VALIDATION_ERROR');

      // Blocked peer (Maya was blocked in earlier test) rejected
      const blockedEmoji = await emitAck(kSocket, 'ping:emoji', {
        toUserId: maya.user.id,
        emoji: '👋',
      });
      assert.equal(blockedEmoji.ok, false);
      assert.equal(blockedEmoji.error.code, 'FORBIDDEN_PEER');

      // Muted peer suppresses emoji ping
      await apiJson(baseUrl, 'PUT', '/api/mutes', {
        token: devi.token,
        body: { scope: 'global', durationMinutes: 30 },
      });
      let heardWhileMuted = false;
      dSocket.on('ping:emoji', () => {
        heardWhileMuted = true;
      });
      const mutedPing = await emitAck(kSocket, 'ping:emoji', {
        toUserId: devi.user.id,
        emoji: '🔥',
      });
      assert.equal(mutedPing.ok, true);
      assert.equal(mutedPing.delivered, false);
      assert.equal(mutedPing.muted, true);
      await new Promise((r) => setTimeout(r, 80));
      assert.equal(heardWhileMuted, false);
      await apiJson(baseUrl, 'DELETE', '/api/mutes/global', { token: devi.token });

      // Activity API contains real metadata-only events (emoji_ping, ptt_ping, call_missed, call_completed)
      const allAct = await apiJson(baseUrl, 'GET', '/api/activity?filter=all&limit=50', {
        token: devi.token,
      });
      assert.equal(allAct.status, 200);
      const types = new Set(allAct.json.events.map((e) => e.type));
      assert.ok(types.has('emoji_ping'));
      assert.ok(types.has('ptt_ping'));
      assert.ok(types.has('call_missed'));
      assert.ok(types.has('call_completed'));

      const missedAct = await apiJson(baseUrl, 'GET', '/api/activity?filter=missed&limit=50', {
        token: devi.token,
      });
      assert.equal(missedAct.status, 200);
      assert.ok(missedAct.json.events.every((e) => e.type === 'call_missed'));

      const callsAct = await apiJson(baseUrl, 'GET', '/api/activity?filter=calls&limit=50', {
        token: devi.token,
      });
      assert.equal(callsAct.status, 200);
      assert.ok(
        callsAct.json.events.every((e) => e.type === 'call_missed' || e.type === 'call_completed'),
      );

      // Remote session revocation disconnects target socket
      const sExtra = (
        await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
          body: { provider: 'google', email: 'devi@kenda.local', deviceLabel: 'SecondDevice' },
        })
      ).json;
      const extraSock = await connectSocket(baseUrl, { auth: { token: sExtra.token } });
      const extraDisconnected = waitForEvent(extraSock, 'disconnect');
      const revokeRes = await apiJson(baseUrl, 'DELETE', '/api/auth/sessions', {
        token: devi.token,
      });
      assert.equal(revokeRes.status, 200);
      assert.ok(revokeRes.json.revokedCount >= 1);
      await extraDisconnected;
      assert.equal(extraSock.connected, false);
      extraSock.close();
    } finally {
      kSocket.close();
      dSocket.close();
      mSocket.close();
    }
  });
});

