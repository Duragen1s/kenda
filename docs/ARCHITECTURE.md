# KENDA — Live Walkie-Talkie Voice App Architecture

> **Status:** Canonical Implementation Blueprint (v1.0)
> **Budget Target:** ₹0 (100% free, open-source, self-hosted)
> **Brand:** **kenda** / **KENDA** (rebranded from Stitch reference *"ten ten"*; lowercase-first voice, `#D80000` vibrant red onboarding, `#000000` pure black live walkie-talkie UI, chunky white lightning-bolt logo with thick black outline)
> **Source of Truth:** `/home/antigravity/stitch_ref/DESIGN.md`, `/home/antigravity/stitch_ref/screens.json`, and all 19 specs in `/home/antigravity/stitch_ref/specs/`

---

## 1. Stack & ₹0 Budget Plan

### Runtime Versions (Verified in Environment)
- **Backend:** Node.js `v22.23.5` (ESM modules)
- **Mobile:** Flutter `3.50.0` (channel `stable`) / Dart `3.14.0`

### Backend Stack (`/home/antigravity/kenda/server`)
| Layer | Choice | Cost | Rationale |
|---|---|---:|---|
| Runtime | Node.js `v22.23.5` (ESM) | ₹0 | Pre-installed; native `node:crypto` & `node:fs` |
| HTTP API | `express` v4/v5 | ₹0 | Lightweight, mature REST routing & middleware |
| Real-time Signaling | `socket.io` v4 | ₹0 | Reliable rooms, ACKs, reconnects, handshake auth |
| Persistence | Repository layer backed by **atomic JSON file store** (`data/kenda.db.json`) | ₹0 | Zero native build deps, **zero experimental warnings**, atomic write (`tmp` → `renameSync`), in-memory index, `:memory:`-style test isolation via temp dir. *Note:* `node:sqlite` (`DatabaseSync`) is available in Node `v22.23.5`, but emits `ExperimentalWarning`; the repository interface is structured so a `node:sqlite` adapter can be swapped in later with zero route changes. |
| Security & Auth | Opaque CSPRNG bearer tokens (SHA-256 hashed in store) + salted SHA-256 OTPs | ₹0 | No hardcoded secrets, instant revocation on logout/delete, zero external auth vendor |
| Media Relay / NAT | Free public STUN (`stun:stun.l.google.com:19302`, `stun:stun1.l.google.com:19302`) | ₹0 | P2P WebRTC audio; see Section 10 for self-hosted TURN (`coturn`) caveat |
| Validation & Headers | `cors` + `helmet` (or lightweight built-in security headers) + explicit schema validators | ₹0 | Minimal deps, strict validation |
| Testing | Node built-in `node:test` + `node:assert/strict` | ₹0 | Zero extra test runner deps |

### Mobile Stack (`/home/antigravity/kenda/mobile`)
| Layer | Package | Cost | Rationale |
|---|---|---:|---|
| UI Framework | Flutter `3.50.0` / Dart `3.14.0` | ₹0 | Single codebase for Android/iOS (and widget-testable on Linux) |
| State Management | `provider` | ₹0 | Lean, stable on Flutter 3.50, zero codegen friction |
| REST Client | `http` | ₹0 | Standard lightweight HTTP client |
| Real-time Signaling | `socket_io_client` | ₹0 | Matches backend `socket.io` v4 protocol |
| Live Audio / WebRTC | `flutter_webrtc` | ₹0 | P2P live voice; wrapped behind a `VoiceEngine` interface with graceful mock/fallback when running in widget tests or headless hosts without audio hardware |
| Local Storage | `shared_preferences` | ₹0 | Persist bearer token, cached user, power-move toggles |
| Typography | `google_fonts` (safe offline fallback) | ₹0 | Uses `Rubik`, `Inter`, and `Space Mono` with `GoogleFonts.config.allowRuntimeFetching = false` or fallback font families in tests/offline mode so missing network never crashes rendering |
| Platform Services | `flutter/services.dart` | ₹0 | Built-in `HapticFeedback`, `Clipboard` (copy PIN) |
| Logo | `CustomPainter` (`KendaLogo`) | ₹0 | Vector chunky white lightning bolt with thick black outline (zero network/asset risk) |

> **Total Monthly Cost:** **₹0** (self-hosted local/LAN/free-tier Node server + local file storage + Google public STUN). No paid SaaS, no API keys required.

---

## 2. Exact Folder Structure

```text
/home/antigravity/kenda/
├── docs/
│   └── ARCHITECTURE.md                  # This document
├── server/
│   ├── package.json                     # ESM ("type": "module"), scripts: start, dev, test, seed
│   ├── .env.example                     # Safe example env vars (no real secrets)
│   ├── data/                            # Gitignored runtime JSON store (created automatically)
│   │   └── kenda.db.json
│   ├── src/
│   │   ├── index.js                     # HTTP server + Socket.IO bootstrap
│   │   ├── app.js                       # Express app factory (testable without listening)
│   │   ├── config.js                    # Env parsing & safe defaults
│   │   ├── db/
│   │   │   ├── store.js                 # Atomic JSON file store (in-memory + tmp-write renameSync)
│   │   │   ├── repositories.js          # Clean repository methods (users, otps, sessions, friends, mutes, blocks, reports, feedback, callLogs)
│   │   │   └── seed.js                  # Idempotent demo seed (Kunjila, Devi, Dev, Ponkra, Maya, Leo)
│   │   ├── lib/
│   │   │   ├── crypto.js                # CSPRNG token/OTP generation, SHA-256 hashing, timing-safe compare
│   │   │   ├── errors.js                # AppError class & consistent error formatter
│   │   │   ├── pin.js                   # XXX-XXX PIN generator & normalizer
│   │   │   └── validation.js            # Strict request body & query validators
│   │   ├── middleware/
│   │   │   ├── auth.js                  # Bearer token resolver & requireAuth guard
│   │   │   ├── rateLimit.js             # Lightweight in-memory OTP/auth rate limiter
│   │   │   └── errorHandler.js          # Central JSON error handler ({ error: { code, message } })
│   │   ├── routes/
│   │   │   ├── health.js                # GET /api/health
│   │   │   ├── auth.js                  # /api/auth/*
│   │   │   ├── users.js                 # /api/users/*
│   │   │   ├── friends.js               # /api/friends/* & /api/requests/*
│   │   │   ├── safety.js                # /api/mutes/*, /api/blocks/*, /api/reports
│   │   │   └── feedback.js              # /api/feedback
│   │   └── signaling/
│   │       ├── index.js                 # Socket.IO server setup & handshake auth
│   │       └── handlers.js              # ptt:*, webrtc:*, presence:*, call:*, friend:* handlers
│   └── test/
│       ├── api.test.js                  # REST contract, auth, age gate, friends, mute/block/report tests
│       └── signaling.test.js            # Socket.IO authz, PTT, WebRTC relay, call lifecycle tests
└── mobile/
    ├── pubspec.yaml
    ├── analysis_options.yaml
    ├── assets/
    │   └── avatars/                     # Optional local placeholder avatar graphics (zero network deps)
    ├── lib/
    │   ├── main.dart                    # App entry, MultiProvider, MaterialApp router
    │   ├── config/
    │   │   ├── env.dart                 # Configurable API/Socket base URL (--dart-define=API_URL=...)
    │   │   └── routes.dart              # Named route constants for all 19 screens
    │   ├── theme/
    │   │   ├── kenda_colors.dart        # Exact DESIGN.md & Stitch Tailwind color tokens
    │   │   ├── kenda_typography.dart    # Rubik / Inter / Space Mono scale with offline fallback
    │   │   └── kenda_theme.dart         # Dark/light ThemeData, shapes, spacing, motion curves
    │   ├── models/
    │   │   ├── user.dart                # User, AgeTier, AuthSession
    │   │   ├── friend.dart              # Friend, FriendRequest, PresenceStatus
    │   │   ├── mute.dart                # MuteState, GlobalMute, FriendMute
    │   │   └── call_state.dart          # ActiveCallState, PttState, IceConfig
    │   ├── services/
    │   │   ├── api_client.dart          # REST wrapper with bearer header & ApiException parsing
    │   │   ├── storage_service.dart     # SharedPreferences wrapper (token, power moves, prefs)
    │   │   ├── signaling_service.dart   # Socket.IO client wrapper & typed event streams
    │   │   └── voice_engine.dart        # flutter_webrtc P2P audio abstraction + safe mock fallback
    │   ├── state/
    │   │   ├── auth_provider.dart       # Session, OTP/demo OAuth, age gate, profile edit, logout/delete
    │   │   ├── friends_provider.dart    # Friends list, PIN lookup, requests, mutes, blocks, reports
    │   │   ├── call_provider.dart       # PTT state, live call invite/accept/end/ghost, speaker/mic
    │   │   └── settings_provider.dart   # Power moves toggles & timed mute shortcut state
    │   ├── widgets/
    │   │   ├── kenda_logo.dart          # CustomPainter chunky white lightning bolt w/ black outline
    │   │   ├── kenda_button.dart        # Pill buttons (primary, white-on-red, ghost, destructive)
    │   │   ├── kenda_avatar.dart        # Rounded/full-bleed avatar w/ online dot & fallback initials
    │   │   ├── kenda_pin_pill.dart      # Tap-to-copy `#K9X-4M2` Space Mono pill + toast
    │   │   ├── kenda_toast.dart         # Floating confirmation toast ("pin copied!", etc.)
    │   │   └── kenda_sheet.dart         # Charcoal #1C1C1E squircle bottom sheet & confirm modal
    │   └── screens/
    │       ├── onboarding_welcome_screen.dart        # 01
    │       ├── add_first_friend_screen.dart          # 02
    │       ├── walkie_home_screen.dart               # 03
    │       ├── friends_pin_drawer_screen.dart        # 04
    │       ├── locked_screen_activity_screen.dart    # 05
    │       ├── settings_screen.dart                  # 06
    │       ├── sign_in_selection_screen.dart         # 07
    │       ├── email_phone_auth_screen.dart          # 08
    │       ├── add_friend_pin_screen.dart            # 09
    │       ├── incoming_friend_request_screen.dart   # 10
    │       ├── connecting_live_call_screen.dart      # 11
    │       ├── friend_options_mute_sheet.dart        # 12
    │       ├── enter_age_screen.dart                 # 13
    │       ├── edit_profile_screen.dart              # 14
    │       ├── power_moves_screen.dart               # 15
    │       ├── legal_stuff_screen.dart               # 16
    │       ├── send_feedback_screen.dart             # 17
    │       ├── danger_zone_screen.dart               # 18
    │       └── verify_otp_screen.dart                # 19
    └── test/
        ├── widget_test.dart             # Smoke & navigation tests for key screens
        └── auth_flow_test.dart          # Age gate, OTP, and state provider tests
```

---

## 3. Database / Persistence Schema

### Atomic JSON Store Shape (`server/data/kenda.db.json`)
```json
{
  "schemaVersion": 1,
  "users": [],
  "auth_otps": [],
  "sessions": [],
  "friendships": [],
  "friend_requests": [],
  "mutes": [],
  "blocks": [],
  "reports": [],
  "feedback": [],
  "call_logs": []
}
```
All mutations execute synchronously in memory against the loaded store, mark dirty, and flush atomically by writing JSON to `<file>.<pid>.<ts>.tmp` and calling `fs.renameSync(tmp, file)`.

### Exact Collection / Table Schemas

#### 3.1 `users`
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `pin` | `string` | Unique, uppercase `XXX-XXX` format (e.g. `K9X-4M2`), charset `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (no ambiguous `0/O/1/I`) |
| `displayName` | `string` | 1–28 chars (trimmed; matches `maxlength="28"` in screen `14`) |
| `avatarUrl` | `string \| null` | Optional relative asset path or data URL (max 200 KB if uploaded/inline) |
| `email` | `string \| null` | Unique (lowercased), nullable for phone/demo users |
| `phone` | `string \| null` | Unique (E.164 normalized), nullable for email/demo users |
| `authProvider` | `'email' \| 'phone' \| 'demo_apple' \| 'demo_google'` | Origin auth method |
| `age` | `number \| null` | Integer `13..120` once verified; `null` until screen `13` completes |
| `ageTier` | `'unverified' \| 'teen' \| 'adult'` | `<13` blocked (never persisted as verified), `13–17` = `'teen'`, `18+` = `'adult'` |
| `isTeenMode` | `boolean` | `true` when `ageTier === 'teen'` |
| `presence` | `'online' \| 'offline' \| 'in_call' \| 'dnd'` | Derived/live status; real-time presence tracked in Socket.IO |
| `lastSeenAt` | `string` (ISO-8601) | Updated on socket connect/disconnect |
| `isDemo` | `boolean` | `true` for seeded demo accounts |
| `createdAt` | `string` (ISO-8601) | Immutable |
| `updatedAt` | `string` (ISO-8601) | Updated on profile/age changes |

#### 3.2 `auth_otps`
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `channel` | `'email' \| 'phone'` | Delivery channel |
| `target` | `string` | Normalized lowercased email or E.164 phone |
| `otpSalt` | `string` | 16-byte random hex salt per OTP |
| `otpHash` | `string` | `sha256(otpSalt + ':' + code)` hex digest (never stores plaintext OTP) |
| `attempts` | `number` | Incremented on every wrong verification attempt |
| `maxAttempts` | `number` | Default `5` |
| `expiresAt` | `string` (ISO-8601) | `createdAt + 5 minutes` |
| `consumedAt` | `string \| null` | Set on successful verify (single-use) or superseded by resend |
| `createdAt` | `string` (ISO-8601) | Used for rate-limit window |

#### 3.3 `sessions` (Opaque Hashed Bearer Tokens)
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `userId` | `string` (FK → `users.id`) | Owner; cascade deleted on account delete |
| `tokenHash` | `string` (SHA-256 hex) | Unique; raw bearer token is never stored in DB |
| `deviceLabel` | `string \| null` | Optional client descriptor (e.g. `"kenda-flutter"`) |
| `expiresAt` | `string` (ISO-8601) | `createdAt + 30 days` |
| `revokedAt` | `string \| null` | Set on logout; revoked tokens immediately rejected |
| `lastUsedAt` | `string` (ISO-8601) | Updated periodically |
| `createdAt` | `string` (ISO-8601) | Immutable |

#### 3.4 `friendships` (Undirected, stored canonically)
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `userAId` | `string` (FK → `users.id`) | Lexicographically smaller userId |
| `userBId` | `string` (FK → `users.id`) | Lexicographically larger userId |
| `createdAt` | `string` (ISO-8601) | Unique index on `(userAId, userBId)` |

#### 3.5 `friend_requests`
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `fromUserId` | `string` (FK → `users.id`) | Sender |
| `toUserId` | `string` (FK → `users.id`) | Recipient |
| `status` | `'pending' \| 'accepted' \| 'declined' \| 'cancelled'` | Only one `'pending'` allowed between a pair |
| `createdAt` | `string` (ISO-8601) | Immutable |
| `respondedAt` | `string \| null` | Set on accept/decline |

#### 3.6 `mutes` (Global DND & Per-Friend Timed Mute)
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `userId` | `string` (FK → `users.id`) | User who applied the mute |
| `targetUserId` | `string \| null` | `null` = **global DND ("mute everyone")**; UUID = per-friend mute |
| `expiresAt` | `string \| null` | ISO-8601 expiry time; `null` = **forever** |
| `createdAt` | `string` (ISO-8601) | Unique on `(userId, targetUserId)` |
| `updatedAt` | `string` (ISO-8601) | Updated when duration changes |

*Note:* Active mute check: `expiresAt === null || new Date(expiresAt).getTime() > Date.now()`. Expired mutes are lazily ignored and pruned on read/write.

#### 3.7 `blocks`
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `blockerId` | `string` (FK → `users.id`) | User who blocked |
| `blockedId` | `string` (FK → `users.id`) | Blocked target |
| `createdAt` | `string` (ISO-8601) | Unique on `(blockerId, blockedId)` |

Blocking automatically removes any existing `friendships` row and declines/cancels any pending `friend_requests` between the pair.

#### 3.8 `reports`
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `reporterId` | `string` (FK → `users.id`) | Reporting user |
| `reportedUserId` | `string` (FK → `users.id`) | Reported user |
| `reason` | `string` | Default `'harassment'` or user-supplied (max 200 chars) |
| `details` | `string \| null` | Optional context (max 500 chars) |
| `status` | `'open' \| 'reviewed'` | Default `'open'` |
| `createdAt` | `string` (ISO-8601) | Immutable |

#### 3.9 `feedback`
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `userId` | `string \| null` (FK → `users.id`) | Authenticated user (or `null` if deleted) |
| `topic` | `'bug report' \| 'feature idea' \| 'audio quality' \| 'just saying hi'` | Matches screen `17` chips |
| `message` | `string` | 1–500 chars (`maxlength="500"` in screen `17`) |
| `includeDiagnostics` | `boolean` | Toggle from screen `17` |
| `diagnostics` | `object \| null` | `{ appVersion, buildNumber, platform, osVersion, displayName }` when opted in |
| `createdAt` | `string` (ISO-8601) | Immutable |

#### 3.10 `call_logs` (Signaling Metadata Only — Never Audio)
| Field | Type | Constraints / Notes |
|---|---|---|
| `id` | `string` (UUID v4) | Primary key |
| `callId` | `string` (UUID v4) | Unique call session identifier |
| `type` | `'ptt' \| 'live_call'` | Interaction mode |
| `callerId` | `string` (FK → `users.id`) | Initiator |
| `calleeId` | `string` (FK → `users.id`) | Recipient |
| `status` | `'invited' \| 'active' \| 'ended' \| 'declined' \| 'ghosted' \| 'missed' \| 'suppressed_muted'` | Terminal or current state |
| `startedAt` | `string` (ISO-8601) | Set on invite / PTT start |
| `acceptedAt` | `string \| null` | Set on `call:accept` |
| `endedAt` | `string \| null` | Set on end/decline/ghost/ptt:stop |
| `durationMs` | `number \| null` | Computed metadata duration |
| `endReason` | `string \| null` | `'caller_end' \| 'callee_end' \| 'ghosted' \| 'declined' \| 'disconnect' \| 'ptt_stop'` |

> **Privacy Guarantee (matches screen `16`):** Live voice audio **never** touches disk or the Node.js server. `call_logs` stores signaling metadata only.

### Optional Future SQLite DDL (`node:sqlite` Adapter)
The exact same fields map 1:1 to SQLite tables using `TEXT` for UUIDs/ISO timestamps/enums, `INTEGER` (`0`/`1`) for booleans, and `TEXT` (JSON) for `diagnostics`.

---

## 4. Authentication & Security Design

### 4.1 Token Strategy: Opaque Hashed Bearer Tokens
- Token generated with `crypto.randomBytes(32).toString('base64url')` (256-bit entropy).
- Stored in `sessions.tokenHash` as `crypto.createHash('sha256').update(rawToken).digest('hex')`.
- Sent by client in REST header `Authorization: Bearer <rawToken>` and Socket.IO handshake `auth: { token: '<rawToken>' }`.
- Zero JWT signing secret required, immune to `alg:none` attacks, immediately revocable on `POST /api/auth/logout` or `DELETE /api/users/me`.

### 4.2 OTP Authentication Flow
1. Client calls `POST /api/auth/request-otp` with `{ channel: 'email' | 'phone', target: '...' }`.
2. Server normalizes `target`, enforces per-target cooldown (30s) & rolling limit (5 per 15 min) via in-memory limiter.
3. Server invalidates previous unconsumed OTPs for `(channel, target)`, creates 6-digit code via `crypto.randomInt(100000, 1000000)`, hashes with random 16-byte `otpSalt`, stores with 5-minute TTL and `maxAttempts: 5`.
4. **Dev-only echo rule:** `devOtp` is included in the response **only** when `NODE_ENV !== 'production' && process.env.DEV_RETURN_OTP !== 'false'`. In production, `devOtp` is strictly omitted and an external email/SMS provider would be plugged in.
5. Client calls `POST /api/auth/verify-otp` with `{ channel, target, code }`.
6. Server verifies unexpired, unconsumed, `attempts < maxAttempts`, using `crypto.timingSafeEqual` on the recomputed hash. Wrong code increments `attempts` and returns `401 INVALID_OTP` (or `429 OTP_MAX_ATTEMPTS` once exhausted).
7. On success: marks `consumedAt`, finds or creates user (assigning unique `XXX-XXX` PIN and default display name from email local-part or `"friend"`), creates session token, and returns `{ token, user, isNewUser }`.

### 4.3 Social Sign-In (`POST /api/auth/oauth`)
- Supports screen `07_sign-in_selection.html` (`Sign in with Apple`, `Sign in with Google`).
- **Explicit dev/demo caveat:** Because real Apple/Google OAuth requires paid developer accounts and registered client secrets (out of scope for ₹0 local build), `POST /api/auth/oauth` operates strictly as a **dev/demo provider exchange** (`isDemo: true`, warning field in response) gated by `ENABLE_DEMO_OAUTH !== 'false'` and **disabled automatically when `NODE_ENV === 'production'`**. It never claims to perform verified production OAuth.

### 4.4 Age Verification Gate (`PATCH /api/users/me/age`)
- Reconciles screen `13_enter_age.html` (which has JS gating at `13` with error `"sorry, you must be 13 or older to continue"`, while subtitle copy mentions `18`):
  - `age < 13`: **BLOCKED** — returns `403 AGE_RESTRICTED` with message `"sorry, you must be 13 or older to continue"`. Does **not** mark user verified.
  - `13 <= age <= 17`: **ALLOWED (Teen Mode)** — sets `ageTier: 'teen'`, `isTeenMode: true`.
  - `18 <= age <= 120`: **ALLOWED (Adult)** — sets `ageTier: 'adult'`, `isTeenMode: false`.
  - Non-integer or `> 120`: `400 VALIDATION_ERROR`.
- *UI Copy Note:* Update the screen `13` subtitle copy from `"you must be at least 18 to use KENDA"` to `"you must be at least 13 to use kenda"` (or clarify teen mode) so UI copy matches the enforced backend rule and screen `13` error message.

### 4.5 Authorization Rules
- Every `/api/*` endpoint except `GET /api/health` and `/api/auth/{request-otp,verify-otp,oauth}` requires a valid, unrevoked, unexpired bearer token.
- Socket.IO handshake **rejects** unauthenticated connections with `connect_error` (`UNAUTHORIZED`).
- Signaling between two users requires:
  1. Authenticated socket & matching `userId`.
  2. Accepted friendship exists between sender and recipient.
  3. Neither user has blocked the other.
- Mute/DND enforcement: if recipient has an active global mute or has muted the sender, server still records call/PTT metadata with `status: 'suppressed_muted'` and informs the sender with `{ delivered: false, muted: true, recipientStatus: 'dnd' }` so **no sound plays out loud** on the muted recipient's device.
- No password storage anywhere; no hardcoded credentials or secrets.

### 4.6 Security Baseline & Environment Flags
| Env Var | Default (dev) | Prod Recommended | Purpose |
|---|---|---|---|
| `PORT` | `4000` | `4000` | HTTP + Socket.IO listen port |
| `HOST` | `0.0.0.0` | `0.0.0.0` | Bind interface (reachable from LAN/emulator) |
| `NODE_ENV` | `development` | `production` | Controls dev OTP & demo OAuth guards |
| `DATA_FILE` | `./data/kenda.db.json` | absolute path | JSON store file path |
| `DEV_RETURN_OTP` | `true` (when non-prod) | `false` | Return `devOtp` in `/auth/request-otp` response |
| `ENABLE_DEMO_OAUTH` | `true` (when non-prod) | `false` | Enable dev/demo `/auth/oauth` exchange |
| `ENABLE_PHONE_SIGNUP` | `true` | configurable | Controls new phone OTP signup (screen `08` modal flag) |
| `SEED_DEMO_DATA` | `true` (when non-prod) | `false` | Auto-seed demo users/friends on empty store |
| `CORS_ORIGINS` | `*` (dev) | explicit allowlist | Allowed CORS origins for Express & Socket.IO |

---

## 5. Exact REST API Contract

- **Base Path:** `/api`
- **Content-Type:** `application/json; charset=utf-8`
- **Auth Header (protected routes):** `Authorization: Bearer <token>`
- **Standard Error Shape (all `4xx`/`5xx`):**
```json
{
  "error": {
    "code": "ERROR_CODE",
    "message": "lowercase human-readable message",
    "details": {}
  }
}
```
(`details` is optional and included only for validation specifics.)

### 5.1 Health
- **`GET /api/health`** (public)
  - `200 OK`:
    ```json
    {
      "status": "ok",
      "service": "kenda-server",
      "version": "1.1.10",
      "build": 596,
      "uptimeSeconds": 42,
      "timestamp": "2026-12-25T21:45:00.000Z"
    }
    ```

### 5.2 Authentication
- **`POST /api/auth/request-otp`** (public, rate-limited)
  - Request:
    ```json
    { "channel": "email", "target": "kunjila@kenda.local" }
    ```
    (`channel`: `'email' | 'phone'`; `target`: valid email or E.164/10-15 digit phone)
  - `200 OK`:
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
    (`devOtp` omitted when `NODE_ENV === 'production'` or `DEV_RETURN_OTP === 'false'`.)
  - Errors: `400 VALIDATION_ERROR`, `403 PHONE_SIGNUP_DISABLED` (when `ENABLE_PHONE_SIGNUP=false` and target is not an existing user), `429 RATE_LIMITED`.

- **`POST /api/auth/verify-otp`** (public)
  - Request:
    ```json
    { "channel": "email", "target": "kunjila@kenda.local", "code": "482910", "deviceLabel": "kenda-flutter" }
    ```
  - `200 OK`:
    ```json
    {
      "token": "base64url-opaque-token",
      "expiresAt": "2027-01-24T21:45:00.000Z",
      "isNewUser": false,
      "user": {
        "id": "uuid",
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
        "createdAt": "2026-12-25T21:00:00.000Z"
      }
    }
    ```
  - Errors: `400 VALIDATION_ERROR`, `401 INVALID_OTP`, `410 OTP_EXPIRED`, `429 OTP_MAX_ATTEMPTS`.

- **`POST /api/auth/oauth`** (public, **dev/demo only**)
  - Request:
    ```json
    { "provider": "google", "email": "kunjila@kenda.local", "displayName": "Kunjila" }
    ```
    (`provider`: `'apple' | 'google'`; `email` & `displayName` optional — defaults to a demo identity)
  - `200 OK`: Same shape as `verify-otp` plus `"demoMode": true, "notice": "dev/demo oauth exchange — not verified production oauth"`.
  - Errors: `400 VALIDATION_ERROR`, `403 DEMO_OAUTH_DISABLED` (in production or when flag is false).

- **`POST /api/auth/logout`** (protected)
  - Request: `{}` (empty body accepted)
  - `200 OK`: `{ "loggedOut": true }`
  - Side effect: Marks session `revokedAt`, disconnects active Socket.IO sessions for that token.

- **`GET /api/auth/me`** (protected)
  - `200 OK`:
    ```json
    {
      "user": { "...": "..." },
      "stats": {
        "friendCount": 2,
        "pendingIncomingRequests": 1,
        "pendingOutgoingRequests": 0,
        "globalMuted": false,
        "globalMuteExpiresAt": null
      }
    }
    ```

### 5.3 Profile & Age Gate
- **`PATCH /api/users/me/age`** (protected)
  - Request: `{ "age": 20 }`
  - `200 OK`: `{ "user": { "...": "...", "age": 20, "ageTier": "adult", "isTeenMode": false } }`
  - Errors: `400 VALIDATION_ERROR` (not integer or `> 120`), `403 AGE_RESTRICTED` (`age < 13`, message: `"sorry, you must be 13 or older to continue"`).

- **`PATCH /api/users/me`** (protected)
  - Request: `{ "displayName": "Kunjila", "avatarUrl": null }` (both optional, at least one required; `displayName` 1–28 chars)
  - `200 OK`: `{ "user": { "...": "..." } }`
  - Errors: `400 VALIDATION_ERROR`.

- **`DELETE /api/users/me`** (protected)
  - Request: `{}`
  - `200 OK`: `{ "deleted": true }`
  - Side effect: Hard-deletes user, sessions, friendships, friend_requests, mutes, blocks; anonymizes feedback (`userId: null`); disconnects active sockets.

### 5.4 Friends & PIN Lookup
- **`GET /api/users/lookup?pin=M8P-2K4`** (protected; alias: **`GET /api/friends/lookup?pin=...`**)
  - Normalizes `#m8p2k4` / `M8P-2K4` / lowercase automatically to `M8P-2K4`.
  - `200 OK`:
    ```json
    {
      "user": {
        "id": "uuid",
        "pin": "M8P-2K4",
        "displayName": "Ponkra",
        "avatarUrl": null,
        "relationship": "incoming_pending"
      }
    }
    ```
    (`relationship`: `'self' | 'friend' | 'outgoing_pending' | 'incoming_pending' | 'none'`)
  - Errors: `400 INVALID_PIN`, `404 USER_NOT_FOUND` (also returned if blocked so blocker/blocked status isn't leaked).

- **`GET /api/friends`** (protected)
  - `200 OK`:
    ```json
    {
      "friends": [
        {
          "id": "uuid",
          "pin": "D4V-9Q1",
          "displayName": "Devi",
          "avatarUrl": null,
          "presence": "online",
          "lastSeenAt": "2026-12-25T21:44:00.000Z",
          "isMutedByMe": false,
          "muteExpiresAt": null,
          "isMutedByFriend": false,
          "friendshipCreatedAt": "2026-12-20T10:00:00.000Z"
        }
      ],
      "globalMute": {
        "active": false,
        "expiresAt": null
      }
    }
    ```
  - Sorted: online first, then `displayName` ascending.

- **`DELETE /api/friends/:friendId`** (protected)
  - `200 OK`: `{ "removed": true, "friendId": "uuid" }`
  - Errors: `404 FRIENDSHIP_NOT_FOUND`.

### 5.5 Friend Requests
- **`GET /api/requests`** (protected)
  - `200 OK`:
    ```json
    {
      "incoming": [
        {
          "id": "req-uuid",
          "fromUser": { "id": "uuid", "pin": "M8P-2K4", "displayName": "Ponkra", "avatarUrl": null },
          "status": "pending",
          "createdAt": "2026-12-25T20:00:00.000Z"
        }
      ],
      "outgoing": []
    }
    ```

- **`POST /api/requests`** (protected)
  - Request: `{ "pin": "M5Y-3N8" }` (accepts optional leading `#`, with or without `-`)
  - `201 Created`:
    ```json
    {
      "request": {
        "id": "req-uuid",
        "toUser": { "id": "uuid", "pin": "M5Y-3N8", "displayName": "Maya", "avatarUrl": null },
        "status": "pending",
        "createdAt": "2026-12-25T21:46:00.000Z"
      }
    }
    ```
  - Side effect: Emits `friend:request` to `user:<toUserId>` over Socket.IO.
  - Errors: `400 INVALID_PIN`, `400 SELF_REQUEST`, `404 USER_NOT_FOUND`, `409 ALREADY_FRIENDS`, `409 REQUEST_EXISTS`, `403 BLOCKED`.

- **`POST /api/requests/:id/accept`** (protected)
  - `200 OK`:
    ```json
    {
      "accepted": true,
      "friend": { "id": "uuid", "pin": "M8P-2K4", "displayName": "Ponkra", "avatarUrl": null, "presence": "online" }
    }
    ```
  - Side effect: Creates `friendships` row, marks request `'accepted'`, emits `friend:accepted` to both `user:<fromUserId>` and `user:<toUserId>`.
  - Errors: `403 FORBIDDEN` (not the recipient), `404 REQUEST_NOT_FOUND`, `409 REQUEST_NOT_PENDING`.

- **`POST /api/requests/:id/decline`** (protected)
  - `200 OK`: `{ "declined": true, "id": "req-uuid" }`
  - Errors: `403 FORBIDDEN`, `404 REQUEST_NOT_FOUND`, `409 REQUEST_NOT_PENDING`.

### 5.6 Mutes, Blocks & Reports
- **`GET /api/mutes`** (protected)
  - `200 OK`:
    ```json
    {
      "global": { "active": false, "expiresAt": null },
      "friends": [
        { "friendId": "uuid", "expiresAt": "2026-12-25T22:45:00.000Z" }
      ]
    }
    ```

- **`PUT /api/mutes`** (protected)
  - Request (set **either** `scope: 'global'` or `friendId`, plus `durationMinutes` or `until`; `null` = **forever ☠️**):
    ```json
    { "scope": "friend", "friendId": "uuid", "durationMinutes": 60 }
    ```
    Or global:
    ```json
    { "scope": "global", "durationMinutes": 240 }
    ```
    Or explicit timestamp / forever:
    ```json
    { "scope": "friend", "friendId": "uuid", "until": null }
    ```
    *Screen `12` presets:* `60` (`1 hour`), `240` (`4 hours`), `480` (`8 hours`), `null` (`forever ☠️`).
    *Screen `15` presets:* `60` (`1h`), `120` (`2h`), `480` (`8h`), `1440` (`24h`).
  - `200 OK`:
    ```json
    {
      "mute": {
        "scope": "friend",
        "friendId": "uuid",
        "active": true,
        "expiresAt": "2026-12-25T22:45:00.000Z"
      }
    }
    ```
  - Side effect: Emits `mute:updated` to user and presence `'dnd'` (if global mute) to friends.
  - Errors: `400 VALIDATION_ERROR`, `404 FRIENDSHIP_NOT_FOUND` (for per-friend mute).

- **`DELETE /api/mutes/global`** (protected)
  - `200 OK`: `{ "unmuted": true, "scope": "global" }`

- **`DELETE /api/mutes/:friendId`** (protected)
  - `200 OK`: `{ "unmuted": true, "scope": "friend", "friendId": "uuid" }`

- **`GET /api/blocks`** (protected)
  - `200 OK`:
    ```json
    {
      "blocks": [
        { "userId": "uuid", "pin": "M5Y-3N8", "displayName": "Maya", "createdAt": "2026-12-25T21:45:00.000Z" }
      ]
    }
    ```

- **`POST /api/blocks/:userId`** (protected)
  - `201 Created`: `{ "blocked": true, "userId": "uuid" }`
  - Side effect: Deletes any friendship and cancels pending requests between the pair.
  - Errors: `400 SELF_BLOCK`, `404 USER_NOT_FOUND`.

- **`DELETE /api/blocks/:userId`** (protected)
  - `200 OK`: `{ "unblocked": true, "userId": "uuid" }`

- **`POST /api/reports`** (protected)
  - Request:
    ```json
    { "reportedUserId": "uuid", "reason": "harassment", "details": "optional note" }
    ```
  - `201 Created`: `{ "reported": true, "reportId": "uuid" }`
  - Errors: `400 VALIDATION_ERROR`, `400 SELF_REPORT`, `404 USER_NOT_FOUND`.

### 5.7 Feedback
- **`POST /api/feedback`** (protected)
  - Request:
    ```json
    {
      "topic": "audio quality",
      "message": "crystal clear over wifi!",
      "includeDiagnostics": true,
      "diagnostics": {
        "appVersion": "1.1.10",
        "buildNumber": 596,
        "platform": "android",
        "osVersion": "15"
      }
    }
    ```
  - `201 Created`: `{ "received": true, "feedbackId": "uuid", "message": "thanks! feedback sent" }`
  - Errors: `400 VALIDATION_ERROR`.

---

## 6. Exact Socket.IO Signaling Contract

### 6.1 Connection & Auth Handshake
- **Endpoint:** same host/port as HTTP server (`ws://<host>:4000`)
- **Client Auth:** `auth: { token: '<raw-bearer-token>' }` (also supports `Authorization: Bearer <token>` header for CLI/test clients).
- Server validates `tokenHash` against `sessions` (must exist, not revoked, not expired) before admitting connection.
- On failure: rejects via `next(new Error('UNAUTHORIZED'))`.
- On success:
  - Attaches `socket.data.userId` and `socket.data.sessionId`.
  - Joins personal room: `user:<userId>`.
  - Marks user online (if not globally muted; if globally muted broadcasts `'dnd'`).
  - Broadcasts `presence:update` to all accepted, unblocked friends.
- On disconnect (when last socket for `userId` closes): marks user `'offline'`, updates `lastSeenAt`, broadcasts `presence:update` to accepted friends.

### 6.2 ICE Configuration (₹0 Free STUN)
Returned in `call:invite` / `call:accept` payloads (and `GET /api/health` optional metadata or client default):
```json
{
  "iceServers": [
    { "urls": "stun:stun.l.google.com:19302" },
    { "urls": "stun:stun1.l.google.com:19302" }
  ]
}
```
> **NAT Caveat:** Public STUN works for most home Wi-Fi and cone NAT networks at ₹0 cost. Users behind strict **symmetric NATs** (some cellular carriers / corporate firewalls) require a self-hosted **TURN server (`coturn`)** configured via `TURN_URL`, `TURN_USERNAME`, `TURN_CREDENTIAL`.

### 6.3 Authorization Check Helper (Enforced on Every Signaling Event)
Before relaying any user-to-user event (`ptt:*`, `webrtc:*`, `call:*`), the server verifies:
1. `toUserId` is valid and `toUserId !== fromUserId`.
2. Users are **accepted friends** (`friendships` row exists).
3. Neither user has **blocked** the other (`blocks` row absent in both directions).
4. On failure: calls ACK `{ ok: false, error: { code: 'FORBIDDEN_PEER', message: 'cannot reach this user' } }` and emits `error` event if no ACK callback was passed.

### 6.4 Events Table

#### Client → Server (with optional ACK callback)
| Event | Payload | Server Action & Relay | ACK Response |
|---|---|---|---|
| `presence:update` | `{ status: 'online' \| 'dnd' \| 'in_call' }` | Updates user presence & relays to accepted unblocked friends | `{ ok: true, status }` |
| `ptt:start` | `{ toUserId, sessionId? }` | Checks friend/block. Checks if recipient muted sender or has global DND. If muted → logs `suppressed_muted`, returns muted ACK. Else logs `ptt`, relays `ptt:start` to `user:<toUserId>`. | `{ ok: true, sessionId, delivered: true \| false, muted: false \| true }` |
| `ptt:stop` | `{ toUserId, sessionId }` | Updates call log `endedAt`/`durationMs`, relays `ptt:stop` to `user:<toUserId>`. | `{ ok: true, sessionId }` |
| `call:invite` | `{ toUserId, callId? }` | Checks friend/block & mute. Logs `live_call` (`invited`), relays `call:invite` to `user:<toUserId>` with `iceServers`. | `{ ok: true, callId, delivered, muted }` |
| `call:accept` | `{ callId, toUserId }` | Verifies active invite. Marks `acceptedAt`/`active`, emits `call:accept` to `user:<toUserId>` with `iceServers`. | `{ ok: true, callId }` |
| `call:decline` | `{ callId, toUserId }` | Marks call `declined`, emits `call:decline` to `user:<toUserId>`. | `{ ok: true, callId }` |
| `call:ghost` | `{ callId, toUserId }` | Marks call `ghosted` ("pull down to ghost"), silently emits `call:ghost` to `user:<toUserId>` without ring/error state. | `{ ok: true, callId }` |
| `call:end` | `{ callId, toUserId }` | Marks call `ended`/`durationMs`, emits `call:end` to `user:<toUserId>`. | `{ ok: true, callId }` |
| `webrtc:offer` | `{ callId, toUserId, sdp }` | Checks friend/block. Relays `{ callId, fromUserId, sdp }` to `user:<toUserId>`. | `{ ok: true }` |
| `webrtc:answer` | `{ callId, toUserId, sdp }` | Checks friend/block. Relays `{ callId, fromUserId, sdp }` to `user:<toUserId>`. | `{ ok: true }` |
| `webrtc:ice` | `{ callId, toUserId, candidate }` | Checks friend/block. Relays `{ callId, fromUserId, candidate }` to `user:<toUserId>`. | `{ ok: true }` |

#### Server → Client Broadcast Events
| Event | Payload | Trigger |
|---|---|---|
| `presence:update` | `{ userId, status, lastSeenAt }` | Friend connects, disconnects, changes status, or toggles global mute |
| `ptt:start` | `{ sessionId, fromUserId, fromDisplayName, startedAt }` | Friend starts holding talk button |
| `ptt:stop` | `{ sessionId, fromUserId, endedAt }` | Friend releases talk button |
| `call:invite` | `{ callId, fromUserId, fromDisplayName, fromAvatarUrl, iceServers, createdAt }` | Friend initiates live call |
| `call:accept` | `{ callId, fromUserId, iceServers, acceptedAt }` | Friend accepts call |
| `call:decline` | `{ callId, fromUserId }` | Friend declines call |
| `call:ghost` | `{ callId, fromUserId }` | Friend pulls down to ghost |
| `call:end` | `{ callId, fromUserId, reason }` | Call ends or peer disconnects |
| `webrtc:offer` | `{ callId, fromUserId, sdp }` | Peer SDP offer |
| `webrtc:answer` | `{ callId, fromUserId, sdp }` | Peer SDP answer |
| `webrtc:ice` | `{ callId, fromUserId, candidate }` | Peer ICE candidate |
| `friend:request` | `{ request: { id, fromUser, status, createdAt } }` | New incoming friend request (updates badge count) |
| `friend:accepted` | `{ friend: { id, pin, displayName, avatarUrl, presence } }` | Outgoing request accepted (unblocks `02` → `03` Home) |
| `mute:updated` | `{ scope, friendId, active, expiresAt }` | Sync mute state across user's devices |
| `error` | `{ code, message }` | Validation/authz error on event without ACK |

---

## 7. Demo Seed Users & Friends

Seeded automatically on startup when `SEED_DEMO_DATA !== 'false'` (non-production) and the database is empty. **Zero hardcoded passwords** — sign in during development/demo via OTP (`POST /api/auth/request-otp` returning `devOtp`) or dev-only `POST /api/auth/oauth` with the demo email.

| Name | PIN | Email | Age / Tier | Initial Role Relative to Kunjila | Spec Reference |
|---|---|---|---|---|---|
| **Kunjila** | `K9X-4M2` | `kunjila@kenda.local` | 22 / `adult` | **Primary demo user** (signed-in profile) | `02`, `04`, `06`, `09`, `14`, `15`, `17`, `18` |
| **Devi** | `D4V-9Q1` | `devi@kenda.local` | 21 / `adult` | **Accepted friend** (online, primary carousel card) | `02`, `03`, `04`, `05`, `11`, `12` |
| **Dev** | `D2V-7L3` | `dev@kenda.local` | 20 / `adult` | **Accepted friend** (offline/idle, 2nd carousel card) | `02`, `03`, `04` |
| **Ponkra** | `M8P-2K4` | `ponkra@kenda.local` | 23 / `adult` | **Pending incoming request** (`badge: 1`) | `03` badge, `04` badge, `10` |
| **Maya** | `M5Y-3N8` | `maya@kenda.local` | 19 / `adult` | Discoverable by PIN (`#M5Y-3N8`) for Add Friend test | `09` |
| **Leo** | `L7O-6R5` | `leo@kenda.local` | 16 / `teen` | Discoverable by PIN (`#L7O-6R5`); teen-mode demo user | `13` |

*(Note: PINs follow the exact 7-character `XXX-XXX` format used across screens `02`, `04`, `09`, `10`, `15`, and `18`.)*

---

## 8. Complete 19-Screen Route Map

Every HTML spec in `/home/antigravity/stitch_ref/specs/` maps 1:1 to a Flutter screen and route:

| # | Stitch Spec File | Route Name & Path | Dart Screen File | Surface | Key UI Elements & Copy (Rebranded to KENDA) | API / Socket Calls | Transitions |
|---|---|---|---|---|---|---|---|
| 01 | `01_onboarding___sign-in.html` | `AppRoutes.welcome` (`/`) | `onboarding_welcome_screen.dart` | Red `#D80000` | Chunky white lightning-bolt logo (`KendaLogo`), white pill `let's go!`, footer `by continuing you agree to our terms & privacy ↗` | None (auto-redirects to Home or Add First Friend if valid token stored) | `let's go!` → `07`; `terms & privacy ↗` → `16` |
| 02 | `02_add_first_friend.html` | `AppRoutes.addFirstFriend` (`/onboarding/add-first-friend`) | `add_first_friend_screen.dart` | Black `#000000` | Top bar settings gear + `PIN: K9X-4M2` copy pill (`pin copied!` toast), `add more friends`, `you need at least 1 friend to accept your request`, 8-slot friend grid (`add` / `WAITING FOR <Name>`), bottom pill `waiting for one of your friend to accept your requ... ⏳` | `GET /api/friends`, `GET /api/requests`, listen `friend:accepted` | Gear → `06`; `add` slot → `09`; on friend accepted (or `skip` demo helper when >=1 friend) → `03` |
| 03 | `03_walkie-talkie_home.html` | `AppRoutes.home` (`/home`) | `walkie_home_screen.dart` | Black `#000000` | Full-bleed active friend photo, top-left profile/friends trigger, top-center pill `👋 Devi ⌄`, `hold to talk` prompt, friend carousel with `#32D74B` online dots, pending requests red badge (`1`), bottom mute button (`volume_off`), push-to-talk hold gesture | `GET /api/friends`, `GET /api/requests`, `PUT/DELETE /api/mutes`, emit `ptt:start`/`ptt:stop`, listen `presence:update`, `ptt:start`/`stop`, `call:invite`, `friend:request` | Profile icon → `04`; Friend pill `⌄` → `12`; Badge `1` → `10`; Tap/connect live → `11`; Preview lock screen (from Power Moves / menu) → `05` |
| 04 | `04_friends___pin_drawer.html` | `AppRoutes.friendsDrawer` (`/friends`) | `friends_pin_drawer_screen.dart` | Black `#000000` / `#1C1C1E` | Search & settings buttons, user profile (`Kunjila`, `PIN: K9X-4M2` copy pill), `add friends` button, `1 friend requests ›` row (red badge), friends list (`Devi`, `Dev`, ...) with `more_horiz` options | `GET /api/friends`, `GET /api/requests` | Settings → `06`; `add friends` → `09`; Requests row → `10`; `more_horiz` → `12`; Tap friend → `03` (selected) |
| 05 | `05_locked-screen_live_activity.html` | `AppRoutes.lockedPreview` (`/live-activity-preview`) | `locked_screen_activity_screen.dart` | Black `#000000` | In-app preview of iOS/Android lock-screen Live Activity card (`lock`, date/time, `Devi`, `speaking live...`, `mute` & `reply live` pills, flashlight/camera decorative icons) | Listen `ptt:start`/`ptt:stop`, optional quick `PUT /api/mutes` & `ptt:start` | Back/dismiss → `03` or `15`; `reply live` → `11` |
| 06 | `06_settings___permissions.html` | `AppRoutes.settings` (`/settings`) | `settings_screen.dart` | Black `#000000` / `#1C1C1E` | Back chevron, profile header (`Kunjila`), menu rows: `edit profile ›`, `power moves ↗ ›`, `legal stuff ›`, `send feedback ›`, `danger zone ›`, footer version `v1.1.10 (596)`, quick confirm sheet (`are you sure you want to log out of KENDA?` → `log out` / `delete account` / `close`) | `POST /api/auth/logout`, `DELETE /api/users/me` | `edit profile` → `14`; `power moves` → `15`; `legal stuff` → `16`; `send feedback` → `17`; `danger zone` → `18` |
| 07 | `07_sign-in_selection.html` | `AppRoutes.signIn` (`/auth/select`) | `sign_in_selection_screen.dart` | Red `#D80000` | Help `?` button, `KENDA` lightning logo, white pills `Sign in with Apple`, `Sign in with Google` (flagged dev/demo), `use phone or email`, bottom `close` | `POST /api/auth/oauth` (dev/demo only) | Apple/Google → `13` (if age unset) / `02` / `03`; `use phone or email` → `08`; `close` → `01` |
| 08 | `08_email___phone_auth.html` | `AppRoutes.emailPhoneAuth` (`/auth/contact`) | `email_phone_auth_screen.dart` | Red `#D80000` | Back chevron, `?`, `email` / `phone` tabs with active dot, text input (`name@email.com` or phone), `send code` pill, country-support modal (`phone sign in is not supported in your country` / `cancel` / `log in`) | `POST /api/auth/request-otp` | `send code` → `19` (passes `channel`, `target`, optional `devOtp` in dev); Back → `07` |
| 09 | `09_add_friend_by__pin.html` | `AppRoutes.addFriendPin` (`/friends/add`) | `add_friend_pin_screen.dart` | Black `#000000` | `close`, `add by #pin`, `ask your friend for their pin`, `#` input (`R4T-8W1`, `maxlength: 7`, auto-hyphen), submit `arrow_forward`, own `PIN: K9X-4M2` copy pill, `Invite your people` share button | `GET /api/users/lookup?pin=...`, `POST /api/requests` | Close → previous (`02`/`04`); Share → OS/clipboard share toast |
| 10 | `10_incoming_friend_request.html` | `AppRoutes.incomingRequest` (`/requests`) | `incoming_friend_request_screen.dart` | Black `#000000` | `close`, friend avatar, `Ponkra`, `PIN: M8P-2K4`, `wants to be your friend`, `accept` pill (white/green), `decline` pill | `GET /api/requests`, `POST /api/requests/:id/accept`, `POST /api/requests/:id/decline` | Accept → `03` (or next pending request); Decline/Close → previous |
| 11 | `11_connecting___live_call.html` | `AppRoutes.liveCall` (`/call`) | `connecting_live_call_screen.dart` | Black `#000000` | Top drag handle `pull down to ghost ⌄`, status pills (`live call` / `connecting`), friend photo & `... Devi` label, bottom controls: `mic_off`, `hold to reply`, red `#D80000` `close` (end call), `volume_up` speaker toggle | Emit/listen `call:invite`, `call:accept`, `call:end`, `call:ghost`, `webrtc:offer`/`answer`/`ice`, `ptt:start`/`stop` | Swipe down (`ghost`) or End Call → `03` |
| 12 | `12_friend_options___timed_mute.html` | `AppRoutes.friendOptions` (`/friends/:id/options`) | `friend_options_mute_sheet.dart` | Charcoal `#1C1C1E` sheet over dimmed `#000000` | 4 sub-views in modal flow: (1) `flag`, `block`, purple `#7C3AED` `mute` (`mute Devi` / `mute everyone`, copy: `you will appear as "do not disturb" no sound will play out loud`); (2) duration picker (`1 hour`, `4 hours`, `8 hours`, `forever ☠️`, `cancel`); (3) block/remove sheet (`block Devi`, `remove as friend`, `cancel`); (4) report confirm (`Are you sure you want to report Devi?`, `cancel`, `report`) | `PUT /api/mutes`, `DELETE /api/mutes/*`, `POST /api/blocks/:userId`, `DELETE /api/friends/:friendId`, `POST /api/reports` | Dismiss/action complete → `03` or `04` |
| 13 | `13_enter_age.html` | `AppRoutes.enterAge` (`/onboarding/age`) | `enter_age_screen.dart` | Red `#D80000` | Back chevron, `?`, `enter your age`, numeric input (placeholder `20`), inline error `sorry, you must be 13 or older to continue`, `continue` pill (*see copy reconciliation note in §4.4*) | `PATCH /api/users/me/age` | `<13` shows inline error; `>=13` → `02` (if 0 friends) or `03` (if >=1 friend) |
| 14 | `14_edit_profile.html` | `AppRoutes.editProfile` (`/settings/profile`) | `edit_profile_screen.dart` | Black `#000000` | Back chevron, `edit profile`, `how your friends see you on KENDA`, avatar + `change image` (action sheet: `take photo`, `choose from library`), `edit name` input (`maxlength: 28`, clear `close`), `friends will see this name when you talk live`, `save changes` pill, toast `profile updated` | `PATCH /api/users/me` | Save/Back → `06` |
| 15 | `15_power_moves.html` | `AppRoutes.powerMoves` (`/settings/power-moves`) | `power_moves_screen.dart` | Black `#000000` / `#1C1C1E` | `auto_awesome power moves`, `pro shortcuts to talk live even faster`, toggles: `lock screen talk`, `pull down to ghost`, `live speaker`, `timed mute` (segmented `1h` / `2h` / `8h` / `24h` slider), `instant pin share` (`K9X-4M2` copy pill → `pin copied!`), `got it` pill | Local `shared_preferences` (`settings_provider.dart`) + optional `PUT /api/mutes` when timed mute toggled on | `lock screen talk` preview → `05`; `got it`/Back → `06` |
| 16 | `16_legal_stuff.html` | `AppRoutes.legalStuff` (`/settings/legal`) | `legal_stuff_screen.dart` | Black `#000000` / `#1C1C1E` | `lock legal stuff`, `terms, privacy & how we protect your voice`, rows: `terms of service`, `privacy policy`, `community guidelines`, `open source licenses` (each opens dark modal sheet), highlighted card `verified_user live voice is never recorded` | Static local legal text | Modal close; Back → `06` or `01` |
| 17 | `17_send_feedback.html` | `AppRoutes.sendFeedback` (`/settings/feedback`) | `send_feedback_screen.dart` | Black `#000000` / `#1C1C1E` | `favorite send feedback`, topic chips (`bug report`, `feature idea`, `audio quality`, `just saying hi`), note textarea (`maxlength: 500`, `write your message...`), `include diagnostics` toggle (`v1.1.10 (596) · Kunjila`), `send feedback` pill, toast `thanks! feedback sent` | `POST /api/feedback` | Send/Back → `06` |
| 18 | `18_danger_zone.html` | `AppRoutes.dangerZone` (`/settings/danger-zone`) | `danger_zone_screen.dart` | Black `#000000` / `#1C1C1E` | `danger zone`, active account card (`Kunjila`, `PIN: K9X-4M2`, `active`), `log out of KENDA` button, `delete account` button, 5-second countdown safety confirmation modal (`wait 5s` → enabled action button, `cancel`, toast `logged out`) | `POST /api/auth/logout`, `DELETE /api/users/me` | Confirmed logout/delete → `01` (clears session & stack) |
| 19 | `19_email___phone_auth.html` | `AppRoutes.verifyOtp` (`/auth/verify`) | `verify_otp_screen.dart` | Red `#D80000` | Back chevron, `?`, `verify code sent`, `enter the 6-digit code sent to <target>`, 6-digit numeric input (`000000`), `resend code` button (with cooldown), `verify` pill; dev builds show a subtle non-intrusive helper chip with `devOtp` when returned by server | `POST /api/auth/verify-otp`, `POST /api/auth/request-otp` (resend) | Verified → `13` (if `age == null`) or `02` (if 0 friends) or `03` (if >=1 friend) |

---

## 9. Design System Tokens Summary (from `DESIGN.md` & Stitch Tailwind Configs)

### Colors
| Token | Hex | Usage |
|---|---|---|
| `primary` (Brand Red) | `#D80000` | Onboarding/auth backgrounds (`01`, `07`, `08`, `13`, `19`), end-call button, pending request badges. *(Note: `DESIGN.md` prose references `#FF0000`, while its YAML and all 19 Stitch Tailwind configs canonically use `#D80000`.)* |
| `primaryContainer` | `#B80000` | Pressed/container state of primary red |
| `secondary` (Online Green) | `#32D74B` | Active friend online dots (`#28CD41` dark container) |
| `tertiary` (Mute Purple) | `#7C3AED` | Mute icons, mute action pills (`#6D28D9` container) |
| `accentBlue` | `#0A84FF` | Secondary informational accent |
| `accentYellow` | `#FFD60A` | Warning / connecting / waiting highlights |
| `error` | `#FF453A` (dark) / `#FF3B30` (light) | Destructive validation & delete alerts |
| `surface` (Pure Black) | `#000000` | Main app background (`02`–`06`, `09`–`12`, `14`–`18`) |
| `surfaceContainerLow` | `#141414` | Subtle card base |
| `surfaceContainer` (Charcoal) | `#1C1C1E` | Bottom sheets, modals, settings groups |
| `surfaceContainerHigh` | `#2C2C2E` | Inputs, secondary buttons, hover states |
| `surfaceContainerHighest` | `#3A3A3C` | Dividers, disabled tracks |
| `onSurface` | `#FFFFFF` | Primary text/icons on dark & red surfaces |
| `onSurfaceVariant` | `#98989F` | Secondary captions & timestamps |
| `outline` | `#636366` | Subtle borders & placeholders |
| `inverseSurface` | `#FFFFFF` | Primary white pill buttons on red/black |
| `inverseOnSurface` | `#000000` | Dark text inside white pill buttons |

### Typography
- **Headlines / Names / Pills:** `Rubik` (weights `700`, `800`) — fallback: system rounded/sans-serif
  - `display-lg`: 40/44 (`-0.5`), `display-lg-mobile`: 32/36 (`-0.4`)
  - `headline-lg`: 32/38 (`-0.3`), `headline-lg-mobile`: 26/30 (`-0.3`), `headline-md`: 20/26 (`-0.2`)
  - `title-lg`: 18/24, `title-md`: 16/22, `label-lg`: 15/20
- **UI Labels / Body:** `Inter` (weights `500`, `600`, `700`) — fallback: system sans-serif
  - `body-lg`: 16/24, `body-md`: 14/20, `body-sm`: 12/16, `label-md`: 13/16, `label-sm`: 12/14
- **PIN Codes:** `Space Mono` (weight `700`) — fallback: `monospace`
  - `mono-lg`: 24/32 (`letterSpacing: 2.0`), `mono-md`: 13/18 (`letterSpacing: 0.5`)

### Layout, Spacing, Shapes & Motion
- **Grid:** Mobile-first `390px` reference viewport on `4px`/`8px` grid; `20px` outer page margin (`gutter-xs: 4`, `sm: 8`, `md: 16`, `lg: 24`, `xl: 32`, `section: 40`).
- **Shapes:** Pill buttons `9999px`; squircle cards/sheets `28px–36px`; default inputs `16px–20px`.
- **Motion:** Button press `100ms` `ease-out`; sheet enter `250ms` `cubic-bezier(0.2, 0, 0, 1)`; sheet exit `150ms` `cubic-bezier(0.3, 0, 1, 1)`.
- **Voice & Copy:** Strictly lowercase UI copy (e.g., `let's go!`, `add more friends`, `hold to talk`, `pull down to ghost`, `learn power moves`), except friend display names (`Kunjila`, `Devi`, `Dev`, `Ponkra`) and brand sign-in labels (`Sign in with Apple`, `Sign in with Google`).

---

## 10. Platform & Scope Caveats (Explicit Transparency)

1. **Social OAuth Verification:** Real Apple / Google sign-in requires external developer consoles, signed JWT verification keys, and OAuth client IDs. The `POST /api/auth/oauth` endpoint is explicitly a **dev/demo exchange** disabled in production.
2. **Email / SMS OTP Delivery:** Sending real emails or SMS messages requires an SMTP/email relay or SMS gateway (paid/quota-limited). In ₹0 dev/test mode, OTPs are generated and hashed identically to production and exposed solely via `devOtp` when `NODE_ENV !== 'production'`.
3. **Symmetric NAT / TURN Relay:** Google's free STUN servers resolve most Wi-Fi NATs, but strict cellular symmetric NATs require deploying a self-hosted **TURN server (`coturn`)** on a publicly routable host.
4. **Push / VoIP Wake-Up:** True background wake-up when the app is terminated requires **APNs PushKit** (iOS, requires paid Apple Developer account) and **FCM high-priority data messages** (Android). While the app is foregrounded/connected, Socket.IO delivers instant signaling.
5. **Lock-Screen Live Activities & Foreground Audio:** Screen `05` (`05_locked-screen_live_activity.html`) is implemented as a faithful **in-app Live Activity preview & interactive simulation**. Native iOS Dynamic Island/Live Activities (`ActivityKit`) and Android foreground microphone services require native platform extensions and store-level signing.
6. **Hardware-Free Test Environments:** `flutter_webrtc` audio tracks require real mic/speaker devices on Android/iOS. The mobile `VoiceEngine` interface cleanly degrades to a simulated live-stream state during Linux widget tests and headless CI while keeping the full Socket.IO + WebRTC SDP/ICE signaling flow wired up.
7. **Phone Sign-In Copy & Age Copy Notes:**
   - Screen `08` displays a country-restriction modal when signing up with phone; `ENABLE_PHONE_SIGNUP` controls whether backend allows new phone signups vs returning logins.
   - Screen `13` has subtitle text referencing `18` while its JS and error message enforce `13`. Backend enforces `<13` blocked, `13–17` teen mode (`isTeenMode: true`), and `18+` adult; mobile UI subtitle should align to `13+` (with teen-mode notice if appropriate).
