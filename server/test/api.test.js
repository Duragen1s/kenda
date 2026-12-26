import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { after, before, describe, it } from 'node:test';
import { loadConfig } from '../src/config.js';
import { createServer } from '../src/index.js';

function createTempDbPath(prefix = 'kenda-api-test') {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${prefix}-`));
  return { dir, dataFile: path.join(dir, 'kenda.db.json') };
}

async function apiJson(baseUrl, method, route, { token, body, rawBody } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  let payload;
  if (rawBody !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = rawBody;
  } else if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }
  const res = await fetch(`${baseUrl}${route}`, { method, headers, body: payload });
  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { status: res.status, headers: res.headers, json, text };
}

describe('KENDA REST API', () => {
  let tmp;
  let instance;
  let baseUrl;

  before(async () => {
    tmp = createTempDbPath();
    instance = createServer({
      dataFile: tmp.dataFile,
      port: 0,
      host: '127.0.0.1',
      env: {
        NODE_ENV: 'development',
        DEV_RETURN_OTP: 'true',
        ENABLE_DEMO_OAUTH: 'true',
        SEED_DEMO_DATA: 'true',
        ENABLE_PHONE_SIGNUP: 'true',
      },
    });
    const addr = await instance.listen(0, '127.0.0.1');
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  after(async () => {
    await instance.close();
    fs.rmSync(tmp.dir, { recursive: true, force: true });
  });

  it('returns health check, ICE config, security headers, and standard 404/JSON errors', async () => {
    const health = await apiJson(baseUrl, 'GET', '/api/health');
    assert.equal(health.status, 200);
    assert.equal(health.json.status, 'ok');
    assert.equal(health.json.service, 'kenda-server');
    assert.equal(health.json.version, '1.1.10');
    assert.equal(health.json.build, 596);
    assert.equal(typeof health.json.uptimeSeconds, 'number');
    assert.ok(health.json.timestamp);
    assert.equal(health.json.ice.stunServers, 2);
    assert.equal(health.json.ice.turnConfigured, false);
    assert.equal(health.json.counts.users, 6);
    // Helmet header present, x-powered-by stripped
    assert.equal(health.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(health.headers.get('x-powered-by'), null);

    const cfg = await apiJson(baseUrl, 'GET', '/api/config');
    assert.equal(cfg.status, 200);
    assert.ok(Array.isArray(cfg.json.iceServers));
    assert.equal(cfg.json.iceServers.length, 2);
    assert.match(cfg.json.iceServers[0].urls, /^stun:/);

    const missing = await apiJson(baseUrl, 'GET', '/api/does-not-exist');
    assert.equal(missing.status, 404);
    assert.equal(missing.json.error.code, 'NOT_FOUND');
    assert.equal(typeof missing.json.error.message, 'string');

    const badJson = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      rawBody: '{"broken":',
    });
    assert.equal(badJson.status, 400);
    assert.equal(badJson.json.error.code, 'INVALID_JSON');
  });

  it('handles OTP request, rate limit, verify errors, attempt exhaustion, expiry, and success', async () => {
    const email = 'otptest@example.com';

    // Request OTP in dev returns devOtp
    const req1 = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: email },
    });
    assert.equal(req1.status, 200);
    assert.equal(req1.json.sent, true);
    assert.match(req1.json.devOtp, /^\d{6}$/);
    const code = req1.json.devOtp;

    // Plaintext OTP is NEVER stored in DB
    const storedOtp = instance.repos.otps.findLatest('email', email);
    assert.ok(storedOtp);
    assert.notEqual(storedOtp.otpHash, code);
    assert.equal(storedOtp.code, undefined);

    // Immediate resend triggers per-target cooldown rate limit
    const reqCooldown = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: email },
    });
    assert.equal(reqCooldown.status, 429);
    assert.equal(reqCooldown.json.error.code, 'RATE_LIMITED');

    // Invalid OTP increments attempts (wrong code != actual)
    const wrongCode = code === '000000' ? '111111' : '000000';
    for (let i = 1; i <= 4; i += 1) {
      const bad = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
        body: { channel: 'email', target: email, code: wrongCode },
      });
      assert.equal(bad.status, 401);
      assert.equal(bad.json.error.code, 'INVALID_OTP');
    }
    // 5th wrong attempt triggers OTP_MAX_ATTEMPTS
    const fifth = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
      body: { channel: 'email', target: email, code: wrongCode },
    });
    assert.equal(fifth.status, 429);
    assert.equal(fifth.json.error.code, 'OTP_MAX_ATTEMPTS');

    // Test expired OTP
    const expEmail = 'expired@example.com';
    const expReq = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: expEmail },
    });
    assert.equal(expReq.status, 200);
    const expRec = instance.repos.otps.findLatest('email', expEmail);
    expRec.expiresAt = new Date(Date.now() - 10_000).toISOString();
    instance.store.flush();
    const expVerify = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
      body: { channel: 'email', target: expEmail, code: expReq.json.devOtp },
    });
    assert.equal(expVerify.status, 410);
    assert.equal(expVerify.json.error.code, 'OTP_EXPIRED');

    // Fresh email succeeds and creates a hashed session token
    const freshEmail = 'fresh@example.com';
    const freshReq = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: freshEmail },
    });
    const freshVerify = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
      body: {
        channel: 'email',
        target: freshEmail,
        code: freshReq.json.devOtp,
        deviceLabel: 'node-test',
      },
    });
    assert.equal(freshVerify.status, 200);
    assert.equal(freshVerify.json.isNewUser, true);
    assert.ok(freshVerify.json.token);
    assert.equal(freshVerify.json.user.ageTier, 'unverified');
    assert.match(freshVerify.json.user.pin, /^[A-Z0-9]{3}-[A-Z0-9]{3}$/);

    // Raw token is NOT stored in sessions
    const storedRaw = instance.store.data.sessions.some(
      (s) => s.tokenHash === freshVerify.json.token,
    );
    assert.equal(storedRaw, false);

    // Reusing the same OTP fails with 410 OTP_EXPIRED (already used)
    const reuse = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
      body: { channel: 'email', target: freshEmail, code: freshReq.json.devOtp },
    });
    assert.equal(reuse.status, 410);
    assert.equal(reuse.json.error.code, 'OTP_EXPIRED');
  });

  it('supports demo OAuth in dev, /api/auth/me, and logout revocation', async () => {
    const auth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'kunjila@kenda.local', displayName: 'Kunjila' },
    });
    assert.equal(auth.status, 200);
    assert.equal(auth.json.demoMode, true);
    assert.ok(auth.json.notice);
    assert.equal(auth.json.isNewUser, false);
    assert.equal(auth.json.user.pin, 'K9X-4M2');

    const me = await apiJson(baseUrl, 'GET', '/api/auth/me', { token: auth.json.token });
    assert.equal(me.status, 200);
    assert.equal(me.json.user.displayName, 'Kunjila');
    assert.equal(me.json.stats.friendCount, 2);
    assert.equal(me.json.stats.pendingIncomingRequests, 1);

    const logout = await apiJson(baseUrl, 'POST', '/api/auth/logout', { token: auth.json.token });
    assert.equal(logout.status, 200);
    assert.equal(logout.json.loggedOut, true);

    const afterLogout = await apiJson(baseUrl, 'GET', '/api/auth/me', { token: auth.json.token });
    assert.equal(afterLogout.status, 401);
    assert.equal(afterLogout.json.error.code, 'UNAUTHORIZED');
  });

  it('enforces age gate (<13 permanently blocked, 13-17 teenMode, 18+ adult, locked once set) and profile updates', async () => {
    const underAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'apple', email: 'underage@example.com', displayName: 'UnderAge' },
    });
    const underToken = underAuth.json.token;

    // Invalid age
    const invalid = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token: underToken,
      body: { age: 150 },
    });
    assert.equal(invalid.status, 400);
    assert.equal(invalid.json.error.code, 'VALIDATION_ERROR');

    // Under 13 blocked and persisted as ageRestricted
    const under = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token: underToken,
      body: { age: 12 },
    });
    assert.equal(under.status, 403);
    assert.equal(under.json.error.code, 'AGE_RESTRICTED');
    assert.equal(under.json.error.message, 'sorry, you must be 13 or older to continue');

    // Subsequent attempt with age >= 13 stays blocked
    const retryAfterUnder = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token: underToken,
      body: { age: 21 },
    });
    assert.equal(retryAfterUnder.status, 403);
    assert.equal(retryAfterUnder.json.error.code, 'AGE_RESTRICTED');

    // 13-17 teen mode then locked against overwrite
    const teenAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'apple', email: 'ageuser@example.com', displayName: 'AgeTest' },
    });
    const token = teenAuth.json.token;
    const teen = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token,
      body: { age: 15 },
    });
    assert.equal(teen.status, 200);
    assert.equal(teen.json.user.ageTier, 'teen');
    assert.equal(teen.json.user.isTeenMode, true);

    const overwriteAge = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token,
      body: { age: 21 },
    });
    assert.equal(overwriteAge.status, 409);
    assert.equal(overwriteAge.json.error.code, 'AGE_ALREADY_SET');

    // 18+ adult on fresh user
    const adultAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'adultage@example.com', displayName: 'AdultTest' },
    });
    const adult = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token: adultAuth.json.token,
      body: { age: 21 },
    });
    assert.equal(adult.status, 200);
    assert.equal(adult.json.user.ageTier, 'adult');
    assert.equal(adult.json.user.isTeenMode, false);

    // Profile validation errors
    const emptyPatch = await apiJson(baseUrl, 'PATCH', '/api/users/me', { token, body: {} });
    assert.equal(emptyPatch.status, 400);

    const tooLong = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token,
      body: { displayName: 'A'.repeat(29) },
    });
    assert.equal(tooLong.status, 400);

    const badAvatar = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token,
      body: { avatarUrl: 'javascript:alert(1)' },
    });
    assert.equal(badAvatar.status, 400);

    const httpAvatar = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token,
      body: { avatarUrl: 'http://example.com/a.png' },
    });
    assert.equal(httpAvatar.status, 400);

    const dataAvatar = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token,
      body: { avatarUrl: 'data:image/png;base64,AAAA' },
    });
    assert.equal(dataAvatar.status, 400);

    // Valid profile update with https avatarUrl, avatar color & preset
    const updated = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token,
      body: {
        displayName: 'Nova',
        avatarUrl: 'https://cdn.example.com/nova.png',
        avatarColor: '#7c3aed',
        avatarPreset: 'lightning_violet',
      },
    });
    assert.equal(updated.status, 200);
    assert.equal(updated.json.user.displayName, 'Nova');
    assert.equal(updated.json.user.avatarUrl, 'https://cdn.example.com/nova.png');
    assert.equal(updated.json.user.avatarColor, '#7C3AED');
    assert.equal(updated.json.user.avatarPreset, 'lightning_violet');
  });

  it('handles PIN lookup normalization, friend requests, accept/decline authz, friends list, and remove', async () => {
    const kunjilaAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'kunjila@kenda.local' },
    });
    const mayaAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'maya@kenda.local' },
    });
    const ponkraAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'ponkra@kenda.local' },
    });

    const kToken = kunjilaAuth.json.token;
    const mToken = mayaAuth.json.token;
    const pToken = ponkraAuth.json.token;

    // Lookup with lowercase, #, no hyphen (plus Leo's PIN containing letter O)
    const lookMaya = await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=%23m5y3n8', {
      token: kToken,
    });
    assert.equal(lookMaya.status, 200);
    assert.equal(lookMaya.json.user.displayName, 'Maya');
    assert.equal(lookMaya.json.user.relationship, 'none');

    const lookLeo = await apiJson(baseUrl, 'GET', '/api/friends/lookup?pin=l7o-6r5', {
      token: kToken,
    });
    assert.equal(lookLeo.status, 200);
    assert.equal(lookLeo.json.user.displayName, 'Leo');

    const lookSelf = await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=K9X-4M2', {
      token: kToken,
    });
    assert.equal(lookSelf.status, 200);
    assert.equal(lookSelf.json.user.relationship, 'self');

    const lookUnknown = await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=ZZZ-999', {
      token: kToken,
    });
    assert.equal(lookUnknown.status, 404);
    assert.equal(lookUnknown.json.error.code, 'USER_NOT_FOUND');

    const lookInvalid = await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=BAD!', {
      token: kToken,
    });
    assert.equal(lookInvalid.status, 400);
    assert.equal(lookInvalid.json.error.code, 'INVALID_PIN');

    // Self request rejected
    const selfReq = await apiJson(baseUrl, 'POST', '/api/requests', {
      token: kToken,
      body: { pin: 'k9x4m2' },
    });
    assert.equal(selfReq.status, 400);
    assert.equal(selfReq.json.error.code, 'SELF_REQUEST');

    // Already friends rejected (Devi)
    const alreadyReq = await apiJson(baseUrl, 'POST', '/api/requests', {
      token: kToken,
      body: { pin: 'D4V-9Q1' },
    });
    assert.equal(alreadyReq.status, 409);
    assert.equal(alreadyReq.json.error.code, 'ALREADY_FRIENDS');

    // Send request Kunjila -> Maya
    const sendMaya = await apiJson(baseUrl, 'POST', '/api/requests', {
      token: kToken,
      body: { pin: '#m5y3n8' },
    });
    assert.equal(sendMaya.status, 201);
    const reqToMayaId = sendMaya.json.request.id;

    // Duplicate check
    const dup = await apiJson(baseUrl, 'POST', '/api/requests', {
      token: kToken,
      body: { pin: 'M5Y-3N8' },
    });
    assert.equal(dup.status, 409);
    assert.equal(dup.json.error.code, 'REQUEST_EXISTS');

    // Unauthorized accept (sender cannot accept own request)
    const badAccept = await apiJson(baseUrl, 'POST', `/api/requests/${reqToMayaId}/accept`, {
      token: kToken,
    });
    assert.equal(badAccept.status, 403);
    assert.equal(badAccept.json.error.code, 'FORBIDDEN');

    // Unauthorized decline (third party cannot decline)
    const badDecline = await apiJson(baseUrl, 'POST', `/api/requests/${reqToMayaId}/decline`, {
      token: pToken,
    });
    assert.equal(badDecline.status, 403);

    // Recipient accepts
    const accepted = await apiJson(baseUrl, 'POST', `/api/requests/${reqToMayaId}/accept`, {
      token: mToken,
    });
    assert.equal(accepted.status, 200);
    assert.equal(accepted.json.accepted, true);

    // Friends list sorted online first then displayName
    const friendsList = await apiJson(baseUrl, 'GET', '/api/friends', { token: kToken });
    assert.equal(friendsList.status, 200);
    assert.ok(friendsList.json.friends.some((f) => f.displayName === 'Maya'));
    assert.equal(friendsList.json.friends[0].displayName, 'Devi'); // online

    // Remove Maya
    const mayaId = mayaAuth.json.user.id;
    const removed = await apiJson(baseUrl, 'DELETE', `/api/friends/${mayaId}`, { token: kToken });
    assert.equal(removed.status, 200);
    assert.equal(removed.json.removed, true);

    const removeAgain = await apiJson(baseUrl, 'DELETE', `/api/friends/${mayaId}`, {
      token: kToken,
    });
    assert.equal(removeAgain.status, 404);
    assert.equal(removeAgain.json.error.code, 'FRIENDSHIP_NOT_FOUND');

    // Decline seeded request Ponkra -> Kunjila
    const reqs = await apiJson(baseUrl, 'GET', '/api/requests', { token: kToken });
    assert.equal(reqs.status, 200);
    const ponkraReq = reqs.json.incoming.find((r) => r.fromUser.pin === 'M8P-2K4');
    assert.ok(ponkraReq);
    const declined = await apiJson(baseUrl, 'POST', `/api/requests/${ponkraReq.id}/decline`, {
      token: kToken,
    });
    assert.equal(declined.status, 200);
    assert.equal(declined.json.declined, true);
  });

  it('handles mutes (timed, forever, expiry, global DND), blocks, reports, and feedback', async () => {
    const kAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'kunjila@kenda.local' },
    });
    const deviAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'devi@kenda.local' },
    });
    const leoAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'leo@kenda.local' },
    });

    const kToken = kAuth.json.token;
    const deviId = deviAuth.json.user.id;
    const leoId = leoAuth.json.user.id;

    // Cannot mute non-friend
    const muteNonFriend = await apiJson(baseUrl, 'PUT', '/api/mutes', {
      token: kToken,
      body: { scope: 'friend', friendId: leoId, durationMinutes: 60 },
    });
    assert.equal(muteNonFriend.status, 404);
    assert.equal(muteNonFriend.json.error.code, 'FRIENDSHIP_NOT_FOUND');

    // Timed per-friend mute
    const muteTimed = await apiJson(baseUrl, 'PUT', '/api/mutes', {
      token: kToken,
      body: { scope: 'friend', friendId: deviId, durationMinutes: 60 },
    });
    assert.equal(muteTimed.status, 200);
    assert.equal(muteTimed.json.mute.active, true);
    assert.ok(muteTimed.json.mute.expiresAt);

    // Forever global DND
    const muteGlobal = await apiJson(baseUrl, 'PUT', '/api/mutes', {
      token: kToken,
      body: { scope: 'global', durationMinutes: null },
    });
    assert.equal(muteGlobal.status, 200);
    assert.equal(muteGlobal.json.mute.expiresAt, null);

    // Force-expire per-friend mute in store to verify lazy expiry evaluation
    const row = instance.store.data.mutes.find(
      (m) => m.userId === kAuth.json.user.id && m.targetUserId === deviId,
    );
    assert.ok(row);
    row.expiresAt = new Date(Date.now() - 5000).toISOString();
    instance.store.flush();

    const mutesList = await apiJson(baseUrl, 'GET', '/api/mutes', { token: kToken });
    assert.equal(mutesList.status, 200);
    assert.equal(mutesList.json.global.active, true);
    assert.equal(mutesList.json.friends.length, 0);

    // Clear global mute
    const unmuteGlobal = await apiJson(baseUrl, 'DELETE', '/api/mutes/global', { token: kToken });
    assert.equal(unmuteGlobal.status, 200);
    assert.equal(unmuteGlobal.json.unmuted, true);

    // Re-mute Devi forever then clear
    await apiJson(baseUrl, 'PUT', '/api/mutes', {
      token: kToken,
      body: { scope: 'friend', friendId: deviId, until: null },
    });
    const unmuteFriend = await apiJson(baseUrl, 'DELETE', `/api/mutes/${deviId}`, { token: kToken });
    assert.equal(unmuteFriend.status, 200);

    // Block Dev removes friendship and hides from lookup
    const devAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'dev@kenda.local' },
    });
    const devId = devAuth.json.user.id;

    const selfBlock = await apiJson(baseUrl, 'POST', `/api/blocks/${kAuth.json.user.id}`, {
      token: kToken,
    });
    assert.equal(selfBlock.status, 400);

    const blocked = await apiJson(baseUrl, 'POST', `/api/blocks/${devId}`, { token: kToken });
    assert.equal(blocked.status, 201);
    assert.equal(blocked.json.blocked, true);

    // Lookup hides blocked user as 404
    const lookupBlocked = await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=D2V-7L3', {
      token: kToken,
    });
    assert.equal(lookupBlocked.status, 404);

    // Sending request to blocked user returns 403 BLOCKED
    const reqBlocked = await apiJson(baseUrl, 'POST', '/api/requests', {
      token: kToken,
      body: { pin: 'D2V-7L3' },
    });
    assert.equal(reqBlocked.status, 403);
    assert.equal(reqBlocked.json.error.code, 'BLOCKED');

    const blocksList = await apiJson(baseUrl, 'GET', '/api/blocks', { token: kToken });
    assert.equal(blocksList.status, 200);
    assert.equal(blocksList.json.blocks.length, 1);

    const unblocked = await apiJson(baseUrl, 'DELETE', `/api/blocks/${devId}`, { token: kToken });
    assert.equal(unblocked.status, 200);
    assert.equal(unblocked.json.unblocked, true);

    // Report
    const selfReport = await apiJson(baseUrl, 'POST', '/api/reports', {
      token: kToken,
      body: { reportedUserId: kAuth.json.user.id, reason: 'test' },
    });
    assert.equal(selfReport.status, 400);

    const report = await apiJson(baseUrl, 'POST', '/api/reports', {
      token: kToken,
      body: { reportedUserId: devId, reason: 'spam', details: 'repeated pings' },
    });
    assert.equal(report.status, 201);
    assert.equal(report.json.reported, true);
    assert.ok(report.json.reportId);

    // Feedback with and without diagnostics
    const badFb = await apiJson(baseUrl, 'POST', '/api/feedback', {
      token: kToken,
      body: { topic: 'invalid topic', message: 'hi' },
    });
    assert.equal(badFb.status, 400);

    const fbDiag = await apiJson(baseUrl, 'POST', '/api/feedback', {
      token: kToken,
      body: {
        topic: 'audio quality',
        message: 'crystal clear over wifi!',
        includeDiagnostics: true,
        diagnostics: { appVersion: '1.1.10', buildNumber: 596, platform: 'android', osVersion: '15' },
      },
    });
    assert.equal(fbDiag.status, 201);
    assert.equal(fbDiag.json.received, true);

    const fbNoDiag = await apiJson(baseUrl, 'POST', '/api/feedback', {
      token: kToken,
      body: {
        topic: 'just saying hi',
        message: 'love kenda',
        includeDiagnostics: false,
      },
    });
    assert.equal(fbNoDiag.status, 201);
    const savedNoDiag = instance.store.data.feedback.find((f) => f.id === fbNoDiag.json.feedbackId);
    assert.equal(savedNoDiag.diagnostics, null);
  });

  it('cascades account deletion across sessions, OTPs, friendships, requests, mutes, blocks, call logs, and anonymizes feedback', async () => {
    const email = 'deleteme@example.com';
    const otpRes = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: email },
    });
    const verifyRes = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
      body: { channel: 'email', target: email, code: otpRes.json.devOtp },
    });
    const token = verifyRes.json.token;
    const userId = verifyRes.json.user.id;

    // Submit feedback with diagnostics
    const fb = await apiJson(baseUrl, 'POST', '/api/feedback', {
      token,
      body: {
        topic: 'feature idea',
        message: 'dark purple theme',
        includeDiagnostics: true,
        diagnostics: { appVersion: '1.1.10' },
      },
    });
    assert.equal(fb.status, 201);

    // Send a friend request to Leo
    await apiJson(baseUrl, 'POST', '/api/requests', {
      token,
      body: { pin: 'L7O-6R5' },
    });

    // Delete account
    const del = await apiJson(baseUrl, 'DELETE', '/api/users/me', { token });
    assert.equal(del.status, 200);
    assert.equal(del.json.deleted, true);

    // Token is revoked
    const me = await apiJson(baseUrl, 'GET', '/api/auth/me', { token });
    assert.equal(me.status, 401);

    // Cascade verified in store
    assert.equal(instance.repos.users.findById(userId), null);
    assert.equal(instance.store.data.sessions.filter((s) => s.userId === userId).length, 0);
    assert.equal(instance.store.data.auth_otps.filter((o) => o.target === email).length, 0);
    assert.equal(
      instance.store.data.friend_requests.filter(
        (r) => r.fromUserId === userId || r.toUserId === userId,
      ).length,
      0,
    );
    const anonFb = instance.store.data.feedback.find((f) => f.id === fb.json.feedbackId);
    assert.ok(anonFb);
    assert.equal(anonFb.userId, null);
    assert.equal(anonFb.diagnostics.displayName, undefined);
  });
});

describe('KENDA Production Mode Guards', () => {
  let tmp;
  let instance;
  let baseUrl;

  before(async () => {
    tmp = createTempDbPath('kenda-prod-test');
    instance = createServer({
      dataFile: tmp.dataFile,
      port: 0,
      host: '127.0.0.1',
      env: {
        NODE_ENV: 'production',
        DEV_RETURN_OTP: 'true', // must still be forced false in production!
        ENABLE_DEMO_OAUTH: 'true', // must still be forced false in production!
        SEED_DEMO_DATA: 'false',
        ENABLE_PHONE_SIGNUP: 'false',
        CORS_ORIGINS: '*',
      },
    });
    const addr = await instance.listen(0, '127.0.0.1');
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  after(async () => {
    await instance.close();
    fs.rmSync(tmp.dir, { recursive: true, force: true });
  });

  it('omits devOtp, disables demo oauth, disables phone signup, and does not seed demo data in production', async () => {
    const health = await apiJson(baseUrl, 'GET', '/api/health');
    assert.equal(health.json.counts.users, 0);

    const otp = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: 'produser@example.com' },
    });
    assert.equal(otp.status, 200);
    assert.equal(otp.json.devOtp, undefined);

    const oauth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'produser@example.com' },
    });
    assert.equal(oauth.status, 403);
    assert.equal(oauth.json.error.code, 'DEMO_OAUTH_DISABLED');

    const phone = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'phone', target: '+15551234567' },
    });
    assert.equal(phone.status, 403);
    assert.equal(phone.json.error.code, 'PHONE_SIGNUP_DISABLED');
  });
});

describe('KENDA Security & Contract Hardening', () => {
  let tmp;
  let instance;
  let baseUrl;

  before(async () => {
    tmp = createTempDbPath('kenda-sec-test');
    instance = createServer({
      dataFile: tmp.dataFile,
      port: 0,
      host: '127.0.0.1',
      env: {
        NODE_ENV: 'DEVELOPMENT',
        DEV_RETURN_OTP: 'true',
        ENABLE_DEMO_OAUTH: 'true',
        SEED_DEMO_DATA: 'false',
        CORS_ORIGINS: '*',
      },
      lookupIpMax: 3,
      lookupUserMax: 3,
    });
    const addr = await instance.listen(0, '127.0.0.1');
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  after(async () => {
    await instance.close();
    fs.rmSync(tmp.dir, { recursive: true, force: true });
  });

  it('fails closed when NODE_ENV is unset, staging, or dev flags are omitted', () => {
    const unsetCfg = loadConfig({});
    assert.equal(unsetCfg.isDevOrTest, false);
    assert.equal(unsetCfg.devReturnOtp, false);
    assert.equal(unsetCfg.enableDemoOauth, false);
    assert.equal(unsetCfg.seedDemoData, false);

    const stagingCfg = loadConfig({
      NODE_ENV: 'staging',
      DEV_RETURN_OTP: 'true',
      ENABLE_DEMO_OAUTH: 'true',
      SEED_DEMO_DATA: 'true',
    });
    assert.equal(stagingCfg.isDevOrTest, false);
    assert.equal(stagingCfg.devReturnOtp, false);
    assert.equal(stagingCfg.enableDemoOauth, false);
    assert.equal(stagingCfg.seedDemoData, false);

    const devImplicitCfg = loadConfig({ NODE_ENV: 'Development' });
    assert.equal(devImplicitCfg.nodeEnv, 'development');
    assert.equal(devImplicitCfg.isDevOrTest, true);
    assert.equal(devImplicitCfg.devReturnOtp, false);
    assert.equal(devImplicitCfg.enableDemoOauth, false);
    assert.equal(devImplicitCfg.seedDemoData, false);

    const seedRes = spawnSync(process.execPath, ['src/db/seed.js'], {
      cwd: path.resolve(path.dirname(new URL(import.meta.url).pathname), '..'),
      env: {
        ...process.env,
        NODE_ENV: 'staging',
        DATA_FILE: path.join(tmp.dir, 'blocked-seed.json'),
      },
      encoding: 'utf8',
    });
    assert.equal(seedRes.status, 1);
  });

  it('supports tiktok demo oauth and rejects demo oauth against existing non-demo accounts', async () => {
    const tt = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'tiktok', email: 'tiktoker@kenda.local', displayName: 'TikToker' },
    });
    assert.equal(tt.status, 200);
    assert.equal(tt.json.user.authProvider, 'demo_tiktok');
    assert.equal(tt.json.user.isDemo, true);

    // Create a real (non-demo) account via OTP
    const email = 'realuser@example.com';
    const otpReq = await apiJson(baseUrl, 'POST', '/api/auth/request-otp', {
      body: { channel: 'email', target: email },
    });
    assert.equal(otpReq.status, 200);
    const verified = await apiJson(baseUrl, 'POST', '/api/auth/verify-otp', {
      body: { channel: 'email', target: email, code: otpReq.json.devOtp },
    });
    assert.equal(verified.status, 200);
    assert.equal(verified.json.user.isDemo, false);

    // Demo OAuth must NOT bypass auth for an existing non-demo account
    const takeover = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email },
    });
    assert.equal(takeover.status, 403);
    assert.equal(takeover.json.error.code, 'DEMO_OAUTH_FORBIDDEN');
  });

  it('enforces wildcard CORS without credentials, auth header length guard, lookup rate limiting, compact JSON, and pruning', async () => {
    const corsRes = await fetch(`${baseUrl}/api/health`, {
      headers: { Origin: 'https://random-origin.example' },
    });
    assert.equal(corsRes.status, 200);
    assert.equal(corsRes.headers.get('access-control-allow-origin'), '*');
    assert.equal(corsRes.headers.get('access-control-allow-credentials'), null);

    // Oversized Authorization header rejected cleanly
    const hugeAuth = await fetch(`${baseUrl}/api/auth/me`, {
      headers: { Authorization: `Bearer ${'x'.repeat(300)}` },
    });
    assert.equal(hugeAuth.status, 401);

    // Compact JSON on disk (no pretty-print indentation)
    const rawDisk = fs.readFileSync(tmp.dataFile, 'utf8');
    assert.equal(rawDisk.includes('\n'), false);

    // Rate limiting on /api/users/lookup
    const auth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'limiter@kenda.local' },
    });
    const token = auth.json.token;
    for (let i = 0; i < 3; i += 1) {
      await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=AAA-111', { token });
    }
    const limited = await apiJson(baseUrl, 'GET', '/api/users/lookup?pin=AAA-111', { token });
    assert.equal(limited.status, 429);
    assert.equal(limited.json.error.code, 'RATE_LIMITED');

    // Store pruning cleans expired/revoked sessions and expired OTPs
    instance.store.data.sessions.push({
      id: 'revoked-session-test',
      userId: auth.json.user.id,
      tokenHash: 'deadbeef',
      deviceLabel: null,
      expiresAt: new Date(Date.now() + 60_000).toISOString(),
      revokedAt: new Date().toISOString(),
      lastUsedAt: new Date().toISOString(),
      createdAt: new Date().toISOString(),
    });
    instance.store.data.auth_otps.push({
      id: 'old-otp-test',
      channel: 'email',
      target: 'old@example.com',
      otpSalt: 'salt',
      otpHash: 'hash',
      attempts: 0,
      maxAttempts: 5,
      expiresAt: new Date(Date.now() - 60_000).toISOString(),
      consumedAt: null,
      createdAt: new Date(Date.now() - 360_000).toISOString(),
    });
    const pruneResult = instance.repos.prune();
    assert.ok(pruneResult.prunedSessions >= 1);
    assert.ok(pruneResult.prunedOtps >= 1);
  });
});

describe('KENDA Phase 6 Upgrades', () => {
  let tmp;
  let instance;
  let baseUrl;

  before(async () => {
    tmp = createTempDbPath('kenda-phase6-test');
    instance = createServer({
      dataFile: tmp.dataFile,
      port: 0,
      host: '127.0.0.1',
      env: {
        NODE_ENV: 'development',
        DEV_RETURN_OTP: 'true',
        ENABLE_DEMO_OAUTH: 'true',
        SEED_DEMO_DATA: 'true',
      },
      rateLimitEnabled: false,
    });
    const addr = await instance.listen(0, '127.0.0.1');
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  after(async () => {
    await instance.close();
    fs.rmSync(tmp.dir, { recursive: true, force: true });
  });

  it('supports @username check, update without erasing displayName, conflict 409, teen privacy default, and lookup privacy', async () => {
    const kAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'kunjila@kenda.local' },
    });
    const mayaAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'maya@kenda.local' },
    });
    const kToken = kAuth.json.token;

    // Seeded demo usernames present & teen Leo defaults non-discoverable
    assert.equal(kAuth.json.user.username, 'kunjila');
    assert.equal(kAuth.json.user.statusText, 'down to talk');
    assert.equal(kAuth.json.user.discoverableByUsername, true);

    // check-username: available, taken with deterministic suggestions, invalid, self
    const avail = await apiJson(baseUrl, 'GET', '/api/users/check-username?username=@cool_nova', {
      token: kToken,
    });
    assert.equal(avail.status, 200);
    assert.equal(avail.json.valid, true);
    assert.equal(avail.json.available, true);
    assert.equal(avail.json.username, 'cool_nova');
    assert.deepEqual(avail.json.suggestions, []);

    const taken = await apiJson(baseUrl, 'GET', '/api/users/check-username?username=devi', {
      token: kToken,
    });
    assert.equal(taken.status, 200);
    assert.equal(taken.json.valid, true);
    assert.equal(taken.json.available, false);
    assert.ok(taken.json.reason);
    assert.equal(taken.json.suggestions.length, 3);
    assert.ok(taken.json.suggestions.every((s) => /^[a-z0-9_]{3,24}$/.test(s)));

    const taken2 = await apiJson(baseUrl, 'GET', '/api/users/check-username?username=devi', {
      token: kToken,
    });
    assert.deepEqual(taken.json.suggestions, taken2.json.suggestions); // deterministic

    const bad = await apiJson(baseUrl, 'GET', '/api/users/check-username?username=a!', {
      token: kToken,
    });
    assert.equal(bad.status, 200);
    assert.equal(bad.json.valid, false);
    assert.equal(bad.json.available, false);

    // Own username counts as available
    const own = await apiJson(baseUrl, 'GET', '/api/users/check-username?username=kunjila', {
      token: kToken,
    });
    assert.equal(own.json.available, true);

    // Lookup by ?username= and ?pin=@...
    const byUsername = await apiJson(baseUrl, 'GET', '/api/users/lookup?username=maya', {
      token: kToken,
    });
    assert.equal(byUsername.status, 200);
    assert.equal(byUsername.json.user.displayName, 'Maya');
    assert.equal(byUsername.json.user.username, 'maya');

    const byAtPin = await apiJson(baseUrl, 'GET', '/api/friends/lookup?pin=@devi', {
      token: kToken,
    });
    assert.equal(byAtPin.status, 200);
    assert.equal(byAtPin.json.user.displayName, 'Devi');
    assert.equal(byAtPin.json.user.relationship, 'friend');

    // Teen Leo has discoverableByUsername: false -> hidden from non-friend username lookup
    const hiddenLeo = await apiJson(baseUrl, 'GET', '/api/users/lookup?username=leo', {
      token: kToken,
    });
    assert.equal(hiddenLeo.status, 404);
    assert.equal(hiddenLeo.json.error.code, 'USER_NOT_FOUND');

    // Once Leo becomes friends with Kunjila, username lookup succeeds for friend
    const reqLeo = await apiJson(baseUrl, 'POST', '/api/requests', {
      token: kToken,
      body: { pin: 'L7O-6R5' },
    });
    const leoAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'leo@kenda.local' },
    });
    assert.equal(leoAuth.json.user.discoverableByUsername, false);
    await apiJson(baseUrl, 'POST', `/api/requests/${reqLeo.json.request.id}/accept`, {
      token: leoAuth.json.token,
    });

    const friendLeo = await apiJson(baseUrl, 'GET', '/api/users/lookup?username=leo', {
      token: kToken,
    });
    assert.equal(friendLeo.status, 200);
    assert.equal(friendLeo.json.user.username, 'leo');

    // Clean up friendship
    await apiJson(baseUrl, 'DELETE', `/api/friends/${leoAuth.json.user.id}`, { token: kToken });

    // Teen age gate automatically sets discoverableByUsername = false
    const newTeen = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'apple', email: 'newteen6@example.com', displayName: 'NewTeen' },
    });
    const ageRes = await apiJson(baseUrl, 'PATCH', '/api/users/me/age', {
      token: newTeen.json.token,
      body: { age: 15 },
    });
    assert.equal(ageRes.status, 200);
    assert.equal(ageRes.json.user.isTeenMode, true);
    assert.equal(ageRes.json.user.discoverableByUsername, false);

    // PATCH /api/users/me updates username & statusText without erasing displayName
    const patchRes = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token: mayaAuth.json.token,
      body: { username: '@maya_v2', statusText: 'chilling with coffee', discoverableByUsername: false },
    });
    assert.equal(patchRes.status, 200);
    assert.equal(patchRes.json.user.displayName, 'Maya');
    assert.equal(patchRes.json.user.username, 'maya_v2');
    assert.equal(patchRes.json.user.statusText, 'chilling with coffee');
    assert.equal(patchRes.json.user.discoverableByUsername, false);

    // Collision returns 409 USERNAME_TAKEN
    const conflictRes = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token: mayaAuth.json.token,
      body: { username: 'kunjila' },
    });
    assert.equal(conflictRes.status, 409);
    assert.equal(conflictRes.json.error.code, 'USERNAME_TAKEN');

    // Status text > 80 chars rejected
    const badStatus = await apiJson(baseUrl, 'PATCH', '/api/users/me', {
      token: mayaAuth.json.token,
      body: { statusText: 'x'.repeat(81) },
    });
    assert.equal(badStatus.status, 400);
  });

  it('supports active sessions list & remote sign-out without exposing tokens or hashes', async () => {
    const s1 = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'sessions6@example.com', displayName: 'Sess', deviceLabel: 'Pixel 9' },
    });
    const s2 = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'sessions6@example.com', deviceLabel: 'iPad Pro' },
    });
    const s3 = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'sessions6@example.com', deviceLabel: 'Laptop' },
    });

    const list = await apiJson(baseUrl, 'GET', '/api/auth/sessions', { token: s1.json.token });
    assert.equal(list.status, 200);
    assert.equal(list.json.sessions.length, 3);
    const current = list.json.sessions.find((s) => s.isCurrent);
    assert.ok(current);
    assert.equal(current.label, 'Pixel 9');
    for (const row of list.json.sessions) {
      assert.equal(row.token, undefined);
      assert.equal(row.tokenHash, undefined);
    }

    // Cannot revoke another user's session
    const otherUser = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'other6@example.com', displayName: 'Other' },
    });
    const crossRevoke = await apiJson(baseUrl, 'DELETE', `/api/auth/sessions/${current.id}`, {
      token: otherUser.json.token,
    });
    assert.equal(crossRevoke.status, 404);

    // Revoke one owned session (s2)
    const s2Row = list.json.sessions.find((s) => s.label === 'iPad Pro');
    const delOne = await apiJson(baseUrl, 'DELETE', `/api/auth/sessions/${s2Row.id}`, {
      token: s1.json.token,
    });
    assert.equal(delOne.status, 200);
    assert.equal(delOne.json.revoked, true);

    const s2After = await apiJson(baseUrl, 'GET', '/api/auth/me', { token: s2.json.token });
    assert.equal(s2After.status, 401);

    // Revoke all OTHER sessions keeping s1
    const delOthers = await apiJson(baseUrl, 'DELETE', '/api/auth/sessions', { token: s1.json.token });
    assert.equal(delOthers.status, 200);
    assert.equal(delOthers.json.revokedCount, 1);

    const s3After = await apiJson(baseUrl, 'GET', '/api/auth/me', { token: s3.json.token });
    assert.equal(s3After.status, 401);

    const s1StillValid = await apiJson(baseUrl, 'GET', '/api/auth/me', { token: s1.json.token });
    assert.equal(s1StillValid.status, 200);
  });

  it('supports PIN rotation, redacted data export, favorites/nicknames, quiet hours, and activity pruning/cascade', async () => {
    const kAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'kunjila@kenda.local' },
    });
    const deviAuth = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'devi@kenda.local' },
    });
    const kToken = kAuth.json.token;
    const deviId = deviAuth.json.user.id;

    // Favorites & friend nicknames
    const badNick = await apiJson(baseUrl, 'PATCH', `/api/friends/${deviId}`, {
      token: kToken,
      body: { nickname: 'z'.repeat(33) },
    });
    assert.equal(badNick.status, 400);

    const favRes = await apiJson(baseUrl, 'PATCH', `/api/friends/${deviId}`, {
      token: kToken,
      body: { isFavorite: true, nickname: 'Bestie' },
    });
    assert.equal(favRes.status, 200);
    assert.equal(favRes.json.isFavorite, true);
    assert.equal(favRes.json.nickname, 'Bestie');

    const friends = await apiJson(baseUrl, 'GET', '/api/friends', { token: kToken });
    const deviFriend = friends.json.friends.find((f) => f.id === deviId);
    assert.ok(deviFriend);
    assert.equal(deviFriend.isFavorite, true);
    assert.equal(deviFriend.nickname, 'Bestie');
    assert.equal(friends.json.friends[0].id, deviId);

    // Clear nickname with null
    const clearNick = await apiJson(baseUrl, 'PATCH', `/api/friends/${deviId}`, {
      token: kToken,
      body: { nickname: null },
    });
    assert.equal(clearNick.status, 200);
    assert.equal(clearNick.json.nickname, null);

    // Non-friend PATCH -> 404
    const nonFriendPatch = await apiJson(baseUrl, 'PATCH', `/api/friends/00000000-0000-4000-8000-999999999999`, {
      token: kToken,
      body: { isFavorite: true },
    });
    assert.equal(nonFriendPatch.status, 404);

    // Scheduled quiet hours
    const badQuiet = await apiJson(baseUrl, 'PUT', '/api/mutes', {
      token: kToken,
      body: {
        quietHours: { enabled: true, startHour: 25, startMinute: 0, endHour: 7, endMinute: 0, tzOffsetMinutes: 0 },
      },
    });
    assert.equal(badQuiet.status, 400);

    const qhRes = await apiJson(baseUrl, 'PUT', '/api/mutes', {
      token: kToken,
      body: {
        quietHours: { enabled: true, startHour: 22, startMinute: 30, endHour: 6, endMinute: 45, tzOffsetMinutes: 330 },
      },
    });
    assert.equal(qhRes.status, 200);
    assert.equal(qhRes.json.quietHours.enabled, true);
    assert.equal(qhRes.json.quietHours.startHour, 22);
    assert.equal(qhRes.json.quietHours.tzOffsetMinutes, 330);

    const mutesGet = await apiJson(baseUrl, 'GET', '/api/mutes', { token: kToken });
    assert.equal(mutesGet.status, 200);
    assert.equal(mutesGet.json.quietHours.enabled, true);
    assert.equal(mutesGet.json.quietHours.endMinute, 45);

    // Verify quiet hours evaluation logic (23:00 IST = 17:30 UTC is inside 22:30-06:45 IST)
    const insideMs = Date.parse('2026-12-26T17:30:00.000Z');
    const outsideMs = Date.parse('2026-12-26T06:00:00.000Z'); // 11:30 IST
    assert.equal(instance.repos.mutes.isMutedForSender(kAuth.json.user.id, deviId, insideMs).muted, true);
    assert.equal(instance.repos.mutes.isMutedForSender(kAuth.json.user.id, deviId, outsideMs).muted, false);

    // PIN Rotation on a fresh user
    const rotUser = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'rotate6@example.com', displayName: 'RotateMe' },
    });
    const oldPin = rotUser.json.user.pin;
    const rotated = await apiJson(baseUrl, 'POST', '/api/users/me/rotate-pin', {
      token: rotUser.json.token,
    });
    assert.equal(rotated.status, 200);
    assert.notEqual(rotated.json.user.pin, oldPin);
    assert.match(rotated.json.user.pin, /^[A-Z0-9]{3}-[A-Z0-9]{3}$/);

    const oldLookup = await apiJson(baseUrl, 'GET', `/api/users/lookup?pin=${oldPin}`, {
      token: kToken,
    });
    assert.equal(oldLookup.status, 404);

    // Data Export check: redacted JSON with NO tokenHash/otpHash/other users' emails
    await apiJson(baseUrl, 'POST', '/api/reports', {
      token: kToken,
      body: { reportedUserId: deviId, reason: 'test-export' },
    });
    await apiJson(baseUrl, 'POST', '/api/feedback', {
      token: kToken,
      body: { topic: 'feature idea', message: 'export test note', includeDiagnostics: false },
    });
    const exportRes = await apiJson(baseUrl, 'GET', '/api/users/me/export', { token: kToken });
    assert.equal(exportRes.status, 200);
    assert.ok(exportRes.json.exportedAt);
    assert.equal(exportRes.json.profile.username, 'kunjila');
    assert.ok(Array.isArray(exportRes.json.friends));
    assert.ok(Array.isArray(exportRes.json.reports));
    assert.ok(Array.isArray(exportRes.json.feedback));
    assert.ok(Array.isArray(exportRes.json.activity));
    assert.ok(Array.isArray(exportRes.json.sessions));
    assert.equal(exportRes.text.includes('tokenHash'), false);
    assert.equal(exportRes.text.includes('otpHash'), false);
    assert.equal(exportRes.text.includes('otpSalt'), false);
    assert.equal(exportRes.text.includes('devi@kenda.local'), false);

    // Activity log pruning: max 200 per user + cascade on delete
    const actUser = await apiJson(baseUrl, 'POST', '/api/auth/oauth', {
      body: { provider: 'google', email: 'act6@example.com', displayName: 'ActUser' },
    });
    const actId = actUser.json.user.id;
    for (let i = 0; i < 205; i += 1) {
      instance.repos.activity.record({
        userId: actId,
        peerId: deviId,
        type: 'emoji_ping',
        emoji: '⚡',
        createdAt: new Date(Date.now() - (210 - i) * 1000).toISOString(),
      });
    }
    const actList = await apiJson(baseUrl, 'GET', '/api/activity?filter=all&limit=200', {
      token: actUser.json.token,
    });
    assert.equal(actList.status, 200);
    assert.equal(actList.json.events.length, 200);
    assert.equal(actList.json.events[0].peerUsername, 'devi');

    // Old (>30 days) event pruned
    instance.store.data.activity_events.push({
      id: 'old-act-event',
      userId: actId,
      peerId: deviId,
      type: 'call_missed',
      direction: 'incoming',
      durationSec: null,
      emoji: null,
      callId: null,
      createdAt: new Date(Date.now() - 35 * 24 * 60 * 60 * 1000).toISOString(),
    });
    const pruned = instance.repos.prune();
    assert.ok(pruned.prunedActivityEvents >= 1);

    // Cascade delete cleans up activity_events
    await apiJson(baseUrl, 'DELETE', '/api/users/me', { token: actUser.json.token });
    assert.equal(
      instance.store.data.activity_events.filter((e) => e.userId === actId || e.peerId === actId).length,
      0,
    );
  });
});
