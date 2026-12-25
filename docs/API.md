# KENDA API & Signaling Reference

Verified directly against `server/src/app.js`, `server/src/config.js`, `server/src/routes/*.js`, `server/src/lib/*.js`, `server/src/middleware/*.js`, and `server/src/signaling/*.js` (`kenda-server` v`1.1.10`, build `596`).

---

## 1. General Conventions

- **Base URL:** `http://<host>:<port>/api` (default `http://0.0.0.0:4000/api`)
- **Content type:** `application/json` (body size limit: `100kb`)
- **Security middleware:** `helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } })`, `x-powered-by` disabled
- **CORS policy:**
  - When `CORS_ORIGINS` contains `*`: `origin: false, credentials: false` in `production`; `origin: '*', credentials: false` in `development`/`test`.
  - When `CORS_ORIGINS` is a comma-separated allowlist: allows listed origins (and requests without an `Origin` header) with `credentials: true`; rejects others with `403 CORS_DENIED`.
- **Authentication:** Opaque 256-bit CSPRNG base64url bearer token passed in the header:
  ```http
  Authorization: Bearer <token>
  ```
  Tokens expire after **30 days**, are stored server-side only as SHA-256 hex digests, and are compared with `crypto.timingSafeEqual`. `lastUsedAt` refreshes at most once per minute.
- **Standard error shape:**
  ```json
  {
    "error": {
      "code": "ERROR_CODE",
      "message": "human readable message",
      "details": {}
    }
  }
  ```
  `details` is omitted when empty/undefined.

### Global Middleware Error Codes

| HTTP | Code | Cause |
| :---: | :--- | :--- |
| `400` | `INVALID_JSON` | Malformed JSON body (`entity.parse.failed`) |
| `403` | `CORS_DENIED` | Request `Origin` not in `CORS_ORIGINS` allowlist |
| `404` | `NOT_FOUND` | Unknown route |
| `413` | `PAYLOAD_TOO_LARGE` | Request body exceeds `100kb` |
| `429` | `RATE_LIMITED` | Rate limit exceeded (`details.retryAfterSeconds` included) |
| `500` | `INTERNAL_ERROR` | Unhandled server error (stack traces never returned) |

### Rate Limits (In-Memory Bounded Maps, `maxKeys = 5000`)

| Limiter | Scope | Default Limit | Applied To |
| :--- | :--- | :--- | :--- |
| `authIp` | Client IP | `30` req / `15 min` | `POST /api/auth/request-otp`, `/verify-otp`, `/oauth` |
| `otpRateLimiter` | `${channel}:${target}` | `30s` cooldown & `5` req / `15 min` | `POST /api/auth/request-otp` |
| `lookupIp` | Client IP | `20` req / `1 min` | `GET /api/users/lookup`, `GET /api/friends/lookup` |
| `lookupUser` | Authenticated user ID | `20` req / `1 min` | `GET /api/users/lookup`, `GET /api/friends/lookup` |
| `requestUser` | Authenticated user ID | `20` req / `1 min` | `POST /api/requests` |
| `reportUser` | Authenticated user ID | `10` req / `1 min` | `POST /api/reports` |
| `feedbackUser` | Authenticated user ID | `10` req / `1 min` | `POST /api/feedback` |
| `socketLimiter` | Per Socket.IO connection | Token bucket: `30` burst, `10`/sec refill | All inbound Socket.IO signaling events |

---

## 2. User Object Shapes

### Full Authenticated User (`sanitizeUser`)

```json
{
  "id": "00000000-0000-4000-8000-000000000001",
  "pin": "K9X-4M2",
  "displayName": "Kunjila",
  "avatarUrl": null,
  "email": "kunjila@kenda.local",
  "phone": null,
  "authProvider": "email",
  "age": 22,
  "ageTier": "adult",
  "isTeenMode": false,
  "isDemo": true,
  "createdAt": "2026-12-20T10:00:00.000Z"
}
```

Optional fields included only when defined: `avatarColor` (`#RRGGBB` or `null`), `avatarPreset` (string or `null`), and `ageRestricted: true` (only when under-13 blocked).

### Public User (`sanitizePublicUser`)

```json
{
  "id": "00000000-0000-4000-8000-000000000002",
  "pin": "D4V-9Q1",
  "displayName": "Devi",
  "avatarUrl": null
}
```

Optional fields included when defined: `avatarColor`, `avatarPreset`.

---

## 3. REST Endpoints

### 3.1 Health & Config

#### `GET /api/health`
- **Auth:** Public
- **Response `200`:**
  ```json
  {
    "status": "ok",
    "service": "kenda-server",
    "version": "1.1.10",
    "build": 596,
    "uptimeSeconds": 120,
    "timestamp": "2026-12-25T21:00:00.000Z",
    "ice": {
      "stunServers": 2,
      "turnConfigured": false
    },
    "counts": {
      "users": 6,
      "friendships": 2,
      "pendingRequests": 1,
      "activeSessions": 1
    }
  }
  ```

#### `GET /api/config`
- **Auth:** Optional Bearer token
- **Behavior:** Unauthenticated callers receive only public Google STUN servers (`stun:stun.l.google.com:19302`, `stun:stun1.l.google.com:19302`). Authenticated callers also receive configured `TURN_*` credentials when `TURN_URL` is set.
- **Response `200`:**
  ```json
  {
    "service": "kenda-server",
    "version": "1.1.10",
    "build": 596,
    "iceServers": [
      { "urls": "stun:stun.l.google.com:19302" },
      { "urls": "stun:stun1.l.google.com:19302" }
    ],
    "features": {
      "demoOauthEnabled": true,
      "phoneSignupEnabled": true
    }
  }
  ```

---

### 3.2 Authentication (`/api/auth`)

#### `POST /api/auth/request-otp`
- **Auth:** Public
- **Rate Limits:** `authIp` + `otpRateLimiter`
- **Request Body:**
  ```json
  {
    "channel": "email",
    "target": "kunjila@kenda.local"
  }
  ```
  - `channel`: `"email"` or `"phone"`
  - `target`: valid email (lowercased, max 254 chars) or phone (10–15 digits, normalized to `+<digits>`)
- **Behavior:** Generates a 6-digit CSPRNG OTP valid for **300 seconds**, max **5** verification attempts, superseding prior unconsumed OTPs for the same channel+target. Stored as salted SHA-256 hash. No real SMS/email provider is wired yet.
- **Response `200`:**
  ```json
  {
    "sent": true,
    "channel": "email",
    "target": "kunjila@kenda.local",
    "expiresInSeconds": 300,
    "resendAfterSeconds": 30,
    "devOtp": "482910"
  }
  ```
  `devOtp` is returned **only** when `DEV_RETURN_OTP=true` AND `NODE_ENV` is `development` or `test`.
- **Errors:** `400 VALIDATION_ERROR`, `403 PHONE_SIGNUP_DISABLED` (when `ENABLE_PHONE_SIGNUP=false` for a new phone user), `429 RATE_LIMITED`.

#### `POST /api/auth/verify-otp`
- **Auth:** Public
- **Rate Limit:** `authIp`
- **Request Body:**
  ```json
  {
    "channel": "email",
    "target": "kunjila@kenda.local",
    "code": "482910",
    "deviceLabel": "kenda-flutter"
  }
  ```
  - `code`: 6 numeric digits (`^\d{6}$`)
  - `deviceLabel`: optional string (trimmed, max 80 chars)
- **Behavior:** Creates user if not found (`age: null`, `ageTier: "unverified"`, `isTeenMode: false`, `isDemo: false`, unique unambiguous `XXX-XXX` PIN). Creates a 30-day session token.
- **Response `200`:**
  ```json
  {
    "token": "<opaque-base64url-token>",
    "expiresAt": "2027-01-24T21:00:00.000Z",
    "isNewUser": false,
    "user": { "...sanitizeUser" }
  }
  ```
- **Errors:** `400 VALIDATION_ERROR`, `401 INVALID_OTP`, `410 OTP_EXPIRED` (expired or already consumed), `429 OTP_MAX_ATTEMPTS`.

#### `POST /api/auth/oauth` *(dev/test demo exchange only)*
- **Auth:** Public (requires `ENABLE_DEMO_OAUTH=true` AND `NODE_ENV` in `development`/`test`)
- **Rate Limit:** `authIp`
- **Request Body:**
  ```json
  {
    "provider": "google",
    "email": "kunjila@kenda.local",
    "displayName": "Kunjila",
    "deviceLabel": "kenda-flutter"
  }
  ```
  - `provider`: `"apple"`, `"google"`, or `"tiktok"`
  - `email`: optional; defaults to `demo-${provider}@kenda.local`
  - `displayName`: optional (1–28 chars)
  - `deviceLabel`: optional (max 80 chars)
- **Security Guard:** Cannot authenticate an existing account where `isDemo !== true` (`403 DEMO_OAUTH_FORBIDDEN`).
- **Response `200`:**
  ```json
  {
    "token": "<opaque-base64url-token>",
    "expiresAt": "2027-01-24T21:00:00.000Z",
    "isNewUser": false,
    "demoMode": true,
    "notice": "dev/demo oauth exchange — not verified production oauth",
    "user": { "...sanitizeUser" }
  }
  ```
- **Errors:** `400 VALIDATION_ERROR`, `403 DEMO_OAUTH_DISABLED`, `403 DEMO_OAUTH_FORBIDDEN`.

#### `POST /api/auth/logout`
- **Auth:** Required
- **Behavior:** Revokes the current session and disconnects all Socket.IO sockets attached to that session ID.
- **Response `200`:** `{ "loggedOut": true }`

#### `GET /api/auth/me`
- **Auth:** Required
- **Response `200`:**
  ```json
  {
    "user": { "...sanitizeUser" },
    "stats": {
      "friendCount": 2,
      "pendingIncomingRequests": 1,
      "pendingOutgoingRequests": 0,
      "globalMuted": false,
      "globalMuteExpiresAt": null
    }
  }
  ```

---

### 3.3 Users & Profile (`/api/users`)

#### `PATCH /api/users/me/age`
- **Auth:** Required
- **Request Body:** `{ "age": 18 }` (integer `0–120`)
- **Behavior (one-time age gate):**
  - `age < 13`: marks user `ageRestricted: true`, `ageTier: "restricted"`, throws `403 AGE_RESTRICTED`.
  - `13 <= age <= 17`: sets `ageTier: "teen"`, `isTeenMode: true`.
  - `age >= 18`: sets `ageTier: "adult"`, `isTeenMode: false`.
- **Response `200`:** `{ "user": { "...sanitizeUser" } }`
- **Errors:** `400 VALIDATION_ERROR`, `403 AGE_RESTRICTED`, `409 AGE_ALREADY_SET`.

#### `PATCH /api/users/me`
- **Auth:** Required
- **Request Body:** Provide at least one field:
  - `displayName`: string, 1–28 chars (trimmed)
  - `avatarUrl`: `https://` URL, safe relative `/path` (no `..`), max 2048 chars, or `null`
  - `avatarColor`: hex `#RRGGBB` (uppercased), or `null`
  - `avatarPreset`: string, 1–40 chars, or `null`
- **Response `200`:** `{ "user": { "...sanitizeUser" } }`
- **Errors:** `400 VALIDATION_ERROR`.

#### `DELETE /api/users/me`
- **Auth:** Required
- **Behavior:** Emits `presence:update` (`offline`) to friends, disconnects all user sockets, cascade-deletes sessions, OTPs (for user's email/phone), friendships, friend requests, mutes, blocks, reports, call logs, and the user record. Anonymizes `feedback.userId` to `null` and strips `diagnostics.displayName`.
- **Response `200`:** `{ "deleted": true }`

#### `GET /api/users/lookup?pin=<pin>`
- **Auth:** Required
- **Rate Limits:** `lookupIp` + `lookupUser`
- **PIN Normalization:** Strips leading `#`, spaces, and hyphens; uppercases; validates `^[A-Z0-9]{6}$` -> `XXX-XXX`.
- **Response `200`:**
  ```json
  {
    "user": {
      "id": "00000000-0000-4000-8000-000000000005",
      "pin": "M5Y-3N8",
      "displayName": "Maya",
      "avatarUrl": null,
      "relationship": "none"
    }
  }
  ```
  `relationship`: `"self" | "friend" | "outgoing_pending" | "incoming_pending" | "none"`.
- **Errors:** `400 INVALID_PIN`, `404 USER_NOT_FOUND` (also returned if blocked either way, preventing enumeration).

---

### 3.4 Friends & Requests (`/api/friends`, `/api/requests`)

#### `GET /api/friends/lookup?pin=<pin>`
- Alias of `GET /api/users/lookup?pin=<pin>` with identical auth, rate limits, response, and errors.

#### `GET /api/friends`
- **Auth:** Required
- **Behavior:** Excludes blocked pairs; computes live Socket.IO presence (coerced to `dnd` when global mute is active); sorts by presence (`online`, `in_call`, `dnd`, `offline`) then `displayName`.
- **Response `200`:**
  ```json
  {
    "friends": [
      {
        "id": "00000000-0000-4000-8000-000000000002",
        "pin": "D4V-9Q1",
        "displayName": "Devi",
        "avatarUrl": null,
        "presence": "online",
        "lastSeenAt": "2026-12-25T21:00:00.000Z",
        "isMutedByMe": false,
        "muteExpiresAt": null,
        "isMutedByFriend": false,
        "friendshipCreatedAt": "2026-12-20T10:05:00.000Z"
      }
    ],
    "globalMute": {
      "active": false,
      "expiresAt": null
    }
  }
  ```

#### `DELETE /api/friends/:friendId`
- **Auth:** Required
- **Behavior:** Deletes friendship and clears mutual per-friend mutes.
- **Response `200`:** `{ "removed": true, "friendId": "<id>" }`
- **Errors:** `400 VALIDATION_ERROR`, `404 FRIENDSHIP_NOT_FOUND`.

#### `GET /api/requests`
- **Auth:** Required
- **Response `200`:**
  ```json
  {
    "incoming": [
      {
        "id": "<request-id>",
        "fromUser": { "...sanitizePublicUser" },
        "status": "pending",
        "createdAt": "2026-12-25T20:00:00.000Z"
      }
    ],
    "outgoing": [
      {
        "id": "<request-id>",
        "toUser": { "...sanitizePublicUser" },
        "status": "pending",
        "createdAt": "2026-12-25T20:00:00.000Z"
      }
    ]
  }
  ```
  Blocked pairs are filtered out.

#### `POST /api/requests`
- **Auth:** Required
- **Rate Limit:** `requestUser`
- **Request Body:** `{ "pin": "M5Y-3N8" }`
- **Behavior:** Creates a pending request and emits `friend:request` via Socket.IO to the recipient.
- **Response `201`:**
  ```json
  {
    "request": {
      "id": "<request-id>",
      "toUser": { "...sanitizePublicUser" },
      "status": "pending",
      "createdAt": "2026-12-25T21:05:00.000Z"
    }
  }
  ```
- **Errors:** `400 INVALID_PIN`, `400 SELF_REQUEST`, `403 BLOCKED`, `404 USER_NOT_FOUND`, `409 ALREADY_FRIENDS`, `409 REQUEST_EXISTS`.

#### `POST /api/requests/:id/accept`
- **Auth:** Required (recipient only)
- **Behavior:** Marks request accepted, creates mutual friendship, emits `friend:accepted` to both sender and recipient.
- **Response `200`:** `{ "accepted": true, "friend": { "...sanitizePublicUser", "presence": "online" } }`
- **Errors:** `400 VALIDATION_ERROR`, `403 FORBIDDEN`, `403 BLOCKED` (also cancels request), `404 REQUEST_NOT_FOUND`, `404 USER_NOT_FOUND`, `409 REQUEST_NOT_PENDING`.

#### `POST /api/requests/:id/decline`
- **Auth:** Required (recipient only)
- **Response `200`:** `{ "declined": true, "id": "<request-id>" }`
- **Errors:** `400 VALIDATION_ERROR`, `403 FORBIDDEN`, `404 REQUEST_NOT_FOUND`, `409 REQUEST_NOT_PENDING`.

---

### 3.5 Safety: Mutes, Blocks, Reports (`/api/mutes`, `/api/blocks`, `/api/reports`)

#### `GET /api/mutes`
- **Auth:** Required
- **Response `200`:**
  ```json
  {
    "global": { "active": false, "expiresAt": null },
    "friends": [{ "friendId": "<id>", "expiresAt": "2026-12-25T22:00:00.000Z" }]
  }
  ```

#### `PUT /api/mutes`
- **Auth:** Required
- **Request Body:**
  ```json
  {
    "scope": "global",
    "durationMinutes": 60
  }
  ```
  - `scope`: `"global"` or `"friend"` (when `"friend"`, `friendId` is required and must be an existing friend)
  - Provide either `durationMinutes` (integer `1–525600` or `null` for forever) **or** `until` (future ISO timestamp or `null` for forever). If both are present, `until` takes precedence.
- **Side Effects:** Emits `mute:updated` to the user. For `scope: "global"`, emits `presence:update` (`dnd`) to friends.
- **Response `200`:**
  ```json
  {
    "mute": {
      "scope": "global",
      "friendId": null,
      "active": true,
      "expiresAt": "2026-12-25T22:00:00.000Z"
    }
  }
  ```
- **Errors:** `400 VALIDATION_ERROR`, `404 FRIENDSHIP_NOT_FOUND`.

#### `DELETE /api/mutes/global`
- **Auth:** Required (route registered before `/:friendId`)
- **Side Effects:** Emits `mute:updated` (`active: false`) to user and restores live `presence:update` to friends.
- **Response `200`:** `{ "unmuted": true, "scope": "global" }`

#### `DELETE /api/mutes/:friendId`
- **Auth:** Required
- **Side Effects:** Emits `mute:updated` (`scope: "friend", active: false`) to user.
- **Response `200`:** `{ "unmuted": true, "scope": "friend", "friendId": "<id>" }`

#### `GET /api/blocks`
- **Auth:** Required
- **Response `200`:**
  ```json
  {
    "blocks": [
      {
        "userId": "<id>",
        "pin": "M5Y-3N8",
        "displayName": "Maya",
        "createdAt": "2026-12-25T21:00:00.000Z"
      }
    ]
  }
  ```

#### `POST /api/blocks/:userId`
- **Auth:** Required
- **Behavior:** Ends any active/invited live calls between the pair (marking `ended`/`blocked` and emitting `call:end` to both), creates block, removes friendship, cancels pending friend requests, and clears mutual mutes.
- **Response `201`:** `{ "blocked": true, "userId": "<id>" }`
- **Errors:** `400 SELF_BLOCK`, `400 VALIDATION_ERROR`, `404 USER_NOT_FOUND`.

#### `DELETE /api/blocks/:userId`
- **Auth:** Required
- **Response `200`:** `{ "unblocked": true, "userId": "<id>" }`

#### `POST /api/reports`
- **Auth:** Required
- **Rate Limit:** `reportUser`
- **Request Body:**
  ```json
  {
    "reportedUserId": "<id>",
    "reason": "harassment",
    "details": "optional context up to 500 chars"
  }
  ```
  - `reason`: optional string (default `"harassment"`, 1–200 chars)
  - `details`: optional string (max 500 chars)
- **Response `201`:** `{ "reported": true, "reportId": "<id>" }`
- **Errors:** `400 SELF_REPORT`, `400 VALIDATION_ERROR`, `404 USER_NOT_FOUND`.

---

### 3.6 Feedback (`/api/feedback`)

#### `POST /api/feedback`
- **Auth:** Required
- **Rate Limit:** `feedbackUser`
- **Request Body:**
  ```json
  {
    "topic": "bug report",
    "message": "audio dropped on wifi switch",
    "includeDiagnostics": true,
    "diagnostics": {
      "appVersion": "1.1.10",
      "buildNumber": 596,
      "platform": "android",
      "osVersion": "15"
    }
  }
  ```
  - `topic`: `"bug report" | "feature idea" | "audio quality" | "just saying hi"`
  - `message`: 1–500 chars
  - `diagnostics`: stored only when `includeDiagnostics` is truthy; sanitized to `{ displayName, appVersion?, buildNumber?, platform?, osVersion? }`
- **Response `201`:**
  ```json
  {
    "received": true,
    "feedbackId": "<id>",
    "message": "thanks! feedback sent"
  }
  ```
- **Errors:** `400 VALIDATION_ERROR`.

---

## 4. Socket.IO Real-Time Signaling

- **Transport:** Socket.IO v4 attached to the same HTTP server (`maxHttpBufferSize: 100 KB`).
- **CORS:** Identical policy to Express (wildcard denied in `production`).
- **Handshake Authentication:** Supply a valid session bearer token via either:
  - `socket.handshake.auth.token`, **or**
  - `Authorization: Bearer <token>` HTTP handshake header.
  Missing/invalid/expired/revoked tokens fail handshake with `Error('UNAUTHORIZED')`.
- **Rooms & Multi-Device Presence:** Each socket joins `user:${userId}`. On connect, presence becomes `dnd` if global mute is active, else `online`. On disconnect, when the user's **last** socket closes, all active/invited `live_call` logs are marked `ended`/`disconnect`, peers receive `call:end`, and friends receive `presence:update` (`offline`).
- **Ack Convention:** Every client-emitted event invokes `ack({ ok: true, ... })` on success or `ack({ ok: false, error: { code, message } })` on failure. If no `ack` callback is supplied on failure, the server emits an `error` event with `{ code, message }`.
- **Rate Limit:** Per-socket token bucket (`capacity: 30`, `refillPerSecond: 10`). Exceeding returns `RATE_LIMITED`.

### Common Signaling Authorization Rules

- **Peer Authorization (`authorizePeer`):** `toUserId` must be a non-empty string (`<= 100` chars), not equal to self, exist in DB, be an accepted friend, and not blocked either way. Failure returns `FORBIDDEN_PEER`.
- **Server-Assigned IDs:** `ptt:start` generates a CSPRNG UUID v4 `sessionId`; `call:invite` generates a CSPRNG UUID v4 `callId`. Any client-supplied ID on those two events is ignored.
- **Active Call Authorization (`authorizeActiveLiveCall`):** Used by `call:decline`, `call:ghost`, `webrtc:offer`, `webrtc:answer`, `webrtc:ice`. Verifies the `callId` exists in `call_logs`, has `type === 'live_call'`, matches the exact `(fromUserId, toUserId)` participant pair, and has status `'invited'` or `'active'`.
- **Mute / DND Suppression:** On `ptt:start` and `call:invite`, if the recipient has an active global mute or per-friend mute for the sender, the server logs `status: 'suppressed_muted'`, does **not** emit to the recipient, and returns `{ ok: true, sessionId|callId, delivered: false, muted: true, recipientStatus: 'dnd' }`. On `webrtc:offer`, `webrtc:answer`, and `webrtc:ice`, muting rejects with `PEER_MUTED`.

### WebRTC Payload Validation

- **SDP (`validateSdp`):** Plain object with `type` in `['offer', 'answer', 'pranswer', 'rollback']`, `sdp` string length `<= 65536` (must be non-empty unless `type === 'rollback'`).
- **ICE Candidate (`validateIceCandidate`):** Plain object with `candidate` string length `<= 4096`; optional `sdpMid` (string `<= 64` or `null`); optional `sdpMLineIndex` (integer `0–100` or `null`).

### Client → Server Events

| Event | Client Payload | Ack (Success) | Server Emit to Peer | Validation / Notes |
| :--- | :--- | :--- | :--- | :--- |
| `presence:update` | `{ status: 'online'\|'dnd'\|'in_call' }` | `{ ok: true, status }` | `presence:update` to friends: `{ userId, status, lastSeenAt }` | `'online'` is coerced to `'dnd'` if global mute is active |
| `ptt:start` | `{ toUserId }` | `{ ok: true, sessionId, delivered, muted, recipientStatus? }` | `ptt:start`: `{ sessionId, fromUserId, fromDisplayName, startedAt }` | Server assigns `sessionId`; suppressed if recipient muted/DND |
| `ptt:stop` | `{ toUserId, sessionId }` | `{ ok: true, sessionId }` | `ptt:stop`: `{ sessionId, fromUserId, endedAt }` | Exact pair & `type === 'ptt'`; idempotent ack if `suppressed_muted` |
| `call:invite` | `{ toUserId }` | `{ ok: true, callId, delivered, muted, recipientStatus? }` | `call:invite`: `{ callId, fromUserId, fromDisplayName, fromAvatarUrl, iceServers, createdAt }` | Server assigns `callId`; suppressed if recipient muted/DND |
| `call:accept` | `{ toUserId, callId }` | `{ ok: true, callId }` | `call:accept`: `{ callId, fromUserId, iceServers, acceptedAt }` | Callee only (`log.calleeId === fromUserId`) and `status === 'invited'` |
| `call:decline` | `{ toUserId, callId }` | `{ ok: true, callId }` | `call:decline`: `{ callId, fromUserId }` | Requires active/invited live call & exact pair |
| `call:ghost` | `{ toUserId, callId }` | `{ ok: true, callId }` | `call:ghost`: `{ callId, fromUserId }` | Requires active/invited live call & exact pair; logs `status: 'ghosted'` |
| `call:end` | `{ toUserId, callId }` | `{ ok: true, callId }` | `call:end`: `{ callId, fromUserId, reason }` | `reason`: `'caller_end'` or `'callee_end'`; idempotent if `suppressed_muted` |
| `webrtc:offer` | `{ toUserId, callId, sdp }` | `{ ok: true }` | `webrtc:offer`: `{ callId, fromUserId, sdp }` | Requires valid SDP, active live call, exact pair, not muted (`PEER_MUTED`) |
| `webrtc:answer` | `{ toUserId, callId, sdp }` | `{ ok: true }` | `webrtc:answer`: `{ callId, fromUserId, sdp }` | Requires valid SDP, active live call, exact pair, not muted (`PEER_MUTED`) |
| `webrtc:ice` | `{ toUserId, callId, candidate }` | `{ ok: true }` | `webrtc:ice`: `{ callId, fromUserId, candidate }` | Requires valid candidate, active live call, exact pair, not muted (`PEER_MUTED`) |

### Additional Server → Client Events (Triggered by REST / Lifecycle)

| Event | Trigger | Recipient | Payload |
| :--- | :--- | :--- | :--- |
| `friend:request` | `POST /api/requests` | Target user | `{ request: { id, fromUser, status: 'pending', createdAt } }` |
| `friend:accepted` | `POST /api/requests/:id/accept` | Both users | `{ friend: { ...sanitizePublicUser, presence } }` |
| `mute:updated` | `PUT /api/mutes`, `DELETE /api/mutes/*` | Requesting user | `{ scope, friendId, active, expiresAt }` |
| `presence:update` | Socket connect/disconnect, global mute/unmute, `DELETE /api/users/me` | Friends | `{ userId, status, lastSeenAt }` |
| `call:end` | Socket disconnect, `POST /api/blocks/:userId` | Peer (or both on block) | `{ callId, fromUserId, reason: 'disconnect'\|'blocked' }` |
| `error` | Invalid event when no `ack` callback provided | Sender socket | `{ code, message }` |

### Signaling Error Codes

| Code | Cause |
| :--- | :--- |
| `UNAUTHORIZED` | Missing/invalid/expired/revoked bearer token during handshake |
| `RATE_LIMITED` | Per-socket token bucket exhausted |
| `VALIDATION_ERROR` | Non-object payload, invalid `status`, missing `callId`/`sessionId`, or invalid SDP/ICE candidate |
| `FORBIDDEN_PEER` | Target is invalid, self, non-friend, blocked, or not part of the referenced call/PTT session |
| `CALL_NOT_FOUND` | Referenced `callId`/`sessionId` missing, wrong type, or already ended |
| `PEER_MUTED` | WebRTC relay blocked because recipient muted sender or has global DND active |

---

## 5. Persistence & Pruning (`JsonStore`)

Data is persisted to `DATA_FILE` using atomic write-to-temp-file + `fs.renameSync` with file mode `0600`. Collections: `users`, `auth_otps`, `sessions`, `friendships`, `friend_requests`, `mutes`, `blocks`, `reports`, `feedback`, `call_logs`.

Automatic pruning runs on startup and every **30 minutes** (unref'd timer):
- Removes expired OTPs and consumed OTPs older than 5 minutes.
- Removes revoked or expired sessions.
- Removes expired mutes.
- Retains active/invited call logs; caps historical call logs at `1000` total entries and `30` days retention.
