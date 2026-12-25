# KENDA

A live walkie-talkie & push-to-talk (PTT) mobile app with ephemeral peer-to-peer WebRTC voice calls, friend `#PIN` discovery, timed mute/DND controls, and a fail-closed Node.js + Socket.IO signaling backend.

- **Server version:** `1.1.10` (build `596`, package `kenda-server`)
- **Mobile client version:** `KendaEnv.appVersion = '1.1.10'` (build `596`, Flutter package `kenda_mobile`)
- **Audio privacy model:** Peer-to-peer WebRTC audio only — voice audio is never recorded or stored on disk or the server.

---

## Architecture Overview

```text
Flutter App (mobile/)                 Node.js Backend (server/)
┌──────────────────────────┐          ┌───────────────────────────────┐
│ 19-screen UI (Provider)  │  REST    │ Express 5 (/api/*)            │
│ KendaApiClient (http)    ├─────────►│  • Auth (OTP / demo OAuth)    │
│ SignalingService (ws)    ├─────────►│  • Users, Friends, Requests   │
│ WebRtcVoiceEngine        │ SocketIO │  • Mutes, Blocks, Reports     │
│  (flutter_webrtc)        │          │  • Feedback, Health & Config  │
└────────────┬─────────────┘          ├───────────────────────────────┤
             │  P2P WebRTC Audio      │ Socket.IO 4 Signaling         │
             │  (STUN / optional TURN)│  • Presence, PTT, Call state  │
             ▼                        │  • SDP/ICE validation & relay │
       Peer Device                    ├───────────────────────────────┤
                                      │ JsonStore (atomic file DB)    │
                                      │  data/kenda.db.json (0600)    │
                                      └───────────────────────────────┘
```

### Repository Structure

```text
kenda/
├── server/                     # Node.js >=22 Express 5 + Socket.IO signaling server
│   ├── .env.example            # Safe example configuration (no secrets)
│   ├── package.json            # Scripts: start, dev, seed, test
│   ├── src/
│   │   ├── index.js            # HTTP + Socket.IO server entry point & graceful shutdown
│   │   ├── app.js              # Express factory, Helmet, CORS, rate limiters, /api routes
│   │   ├── config.js           # Fail-closed env loader & STUN/TURN server config
│   │   ├── db/
│   │   │   ├── store.js        # Atomic JSON file store (temp file + renameSync, mode 0600)
│   │   │   ├── repositories.js # Users, OTPs, sessions, friendships, requests, mutes, blocks, reports, feedback, call logs
│   │   │   └── seed.js         # Idempotent demo data seeder (dev/test only)
│   │   ├── lib/                # crypto.js, errors.js, pin.js, validation.js
│   │   ├── middleware/         # auth.js, errorHandler.js, rateLimit.js
│   │   ├── routes/             # health.js, auth.js, users.js, friends.js, safety.js, feedback.js
│   │   └── signaling/          # index.js (handshake auth, presence), handlers.js (PTT/call/WebRTC)
│   └── test/                   # api.test.js, signaling.test.js (node:test)
├── mobile/                     # Flutter client (Dart SDK ^3.14.0)
│   ├── pubspec.yaml            # provider, http, socket_io_client, shared_preferences, google_fonts, flutter_webrtc
│   ├── lib/
│   │   ├── main.dart           # App bootstrap, Provider graph, 19 named routes
│   │   ├── config/             # env.dart (API_URL & STUN defaults), routes.dart
│   │   ├── models/             # user.dart, friend.dart, call_state.dart, mute.dart, demo_seed.dart
│   │   ├── services/           # api_client.dart, signaling_service.dart, storage_service.dart, voice_engine.dart
│   │   ├── state/              # auth_provider.dart, friends_provider.dart, call_provider.dart, settings_provider.dart
│   │   ├── theme/              # kenda_colors.dart, kenda_theme.dart, kenda_typography.dart
│   │   ├── widgets/            # Reusable KENDA UI components
│   │   └── screens/            # All 19 screens
│   └── test/                   # auth_flow_test.dart, qa_contract_test.dart, widget_test.dart
└── docs/
    ├── API.md                  # Verified REST & Socket.IO API contract
    └── ARCHITECTURE.md         # Original architectural design document
```

> **Note:** For the exact, code-verified REST endpoints, Socket.IO signaling protocol, validation rules, rate limits, and error codes, see [docs/API.md](docs/API.md).

---

## Quick Start

### Prerequisites

- **Node.js `>= 22.0.0`** (uses built-in `node:test` and `node --watch`)
- **Flutter SDK** compatible with Dart `^3.14.0` (see `mobile/pubspec.yaml`)

### 1. Server Setup

```bash
cd server
npm install
cp .env.example .env
npm run seed    # Optional: populates demo users into DATA_FILE (dev/test only)
npm run dev     # Starts with --watch on http://0.0.0.0:4000
```

Available server scripts (`server/package.json`):

| Command | Description |
| :--- | :--- |
| `npm start` | Runs `node src/index.js` |
| `npm run dev` | Runs `node --watch src/index.js` |
| `npm run seed` | Runs `node src/db/seed.js` (refuses to run outside `development` or `test`) |
| `npm test` | Runs `node --test test/*.test.js` |

Verify the server is healthy:

```bash
curl http://127.0.0.1:4000/api/health
```

### 2. Mobile App Setup

```bash
cd mobile
flutter pub get
flutter run
```

Override the backend URL at build/run time with `--dart-define`:

```bash
# Example pointing a physical device at your LAN machine
flutter run --dart-define=API_URL=http://192.168.1.10:4000
```

Default API base URL (`mobile/lib/config/env.dart`):

- **Android emulator:** `http://10.0.2.2:4000`
- **All other platforms (iOS Simulator, web, desktop):** `http://127.0.0.1:4000`

> **Tip for live local testing:** `SettingsProvider` defaults `demoMode` to `true` on first launch so the app can run offline without a backend. To connect to your live server, open **Settings** (Screen `06`, `/settings`), disable **Demo Mode**, and confirm or update the Server URL. Note that Flutter release builds require `https://` for custom server URLs.

Static analysis, tests, and Android APK build:

```bash
cd mobile
flutter analyze
flutter test
flutter build apk --release
```

> **Note:** `mobile/android/app/build.gradle.kts` currently signs `release` builds with debug keys until a production release keystore is configured.

---

## Environment Variables (`server/`)

Configuration is loaded by `server/src/config.js` with **fail-closed defaults** (see `server/.env.example`):

| Variable | `loadConfig()` Default | `.env.example` Value | Notes |
| :--- | :--- | :--- | :--- |
| `NODE_ENV` | `production` | `development` | When unset, defaults to `production` (fail-closed). |
| `PORT` | `4000` | `4000` | Integer `0–65535`. |
| `HOST` | `0.0.0.0` | `0.0.0.0` | Bind interface. |
| `DATA_FILE` | `./data/kenda.db.json` | `./data/kenda.db.json` | Relative paths resolve against `server/`. Written atomically with mode `0600`. |
| `DEV_RETURN_OTP` | `false` | `true` | Only active when explicitly `'true'` **and** `NODE_ENV` is `development` or `test`. Includes `devOtp` in `/api/auth/request-otp`. |
| `ENABLE_DEMO_OAUTH` | `false` | `true` | Only active when explicitly `'true'` **and** `NODE_ENV` is `development` or `test`. Enables `POST /api/auth/oauth`. |
| `SEED_DEMO_DATA` | `false` | `true` | Only active when explicitly `'true'` **and** `NODE_ENV` is `development` or `test`. Auto-seeds on startup if the store is empty. |
| `ENABLE_PHONE_SIGNUP` | `true` | `true` | When `false`, new phone numbers receive `403 PHONE_SIGNUP_DISABLED` on OTP request. Existing phone users can still sign in. |
| `CORS_ORIGINS` | `*` | `*` | Comma-separated origin allowlist. In `production`, wildcard `*` is disabled (`origin: false`, `credentials: false`). Explicit allowlists enable `credentials: true`. |
| `TURN_URL` | `null` | *(commented out)* | Optional self-hosted `coturn` URL (e.g. `turn:turn.example.com:3478`). |
| `TURN_USERNAME` | `null` | *(commented out)* | Optional TURN username (sent only to authenticated sessions). |
| `TURN_CREDENTIAL` | `null` | *(commented out)* | Optional TURN credential (sent only to authenticated sessions). |

### Production Safety Guards

When `NODE_ENV=production` (or when `NODE_ENV` is omitted):

- `DEV_RETURN_OTP`, `ENABLE_DEMO_OAUTH`, and `SEED_DEMO_DATA` are forcibly `false` regardless of environment values.
- `npm run seed` exits with code `1` and refuses to modify data.
- Wildcard `CORS_ORIGINS=*` is rejected (`origin: false`).
- `GET /api/config` exposes only public Google STUN servers to unauthenticated callers; TURN credentials are returned only to authenticated sessions (and in `call:invite` / `call:accept` signaling payloads).

---

## Demo Seed Data

When `SEED_DEMO_DATA=true` in `development`/`test` (on an empty store) or via `npm run seed`, `server/src/db/seed.js` creates 6 demo accounts with **no hardcoded passwords or tokens**:

| Display Name | `#PIN` | Email | Age | Tier / Mode | Seeded Presence |
| :--- | :--- | :--- | :---: | :--- | :--- |
| Kunjila | `K9X-4M2` | `kunjila@kenda.local` | 22 | `adult` | `online` |
| Devi | `D4V-9Q1` | `devi@kenda.local` | 21 | `adult` | `online` |
| Dev | `D2V-7L3` | `dev@kenda.local` | 20 | `adult` | `offline` |
| Ponkra | `M8P-2K4` | `ponkra@kenda.local` | 23 | `adult` | `online` |
| Maya | `M5Y-3N8` | `maya@kenda.local` | 19 | `adult` | `offline` |
| Leo | `L7O-6R5` | `leo@kenda.local` | 16 | `teen` (`isTeenMode: true`) | `offline` |

Pre-seeded relationships:

- **Mutual friendships:** `Kunjila <-> Devi`, `Kunjila <-> Dev`
- **Pending incoming friend request:** `Ponkra -> Kunjila`

> **Signing in as a demo user (dev/test):** Request an email OTP via `POST /api/auth/request-otp` (e.g. `kunjila@kenda.local`). With `DEV_RETURN_OTP=true` in `development`, the response includes `devOtp` to pass to `POST /api/auth/verify-otp`. Note that `POST /api/auth/oauth` also only authenticates accounts marked `isDemo: true` and refuses non-demo accounts.
>
> **PIN charset note:** Newly generated PINs use an unambiguous 32-character charset (`ABCDEFGHJKLMNPQRSTUVWXYZ23456789`, excluding `0`, `O`, `1`, `I`). `normalizePin()` accepts `[A-Z0-9]{6}` so seeded demo PINs like Leo's `L7O-6R5` remain valid.

The Flutter app includes a matching offline fallback seed (`mobile/lib/models/demo_seed.dart`) with local `demo-*` IDs used when Demo Mode is enabled or the server is unreachable.

---

## 19-Screen Inventory & Route Table

Matches `mobile/lib/config/routes.dart`, `mobile/lib/main.dart`, and `mobile/lib/screens/*.dart`:

| # | Route Name | Path | Widget Class | File | Summary |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 01 | `AppRoutes.welcome` | `/` | `OnboardingWelcomeScreen` | `onboarding_welcome_screen.dart` | Onboarding & sign-in welcome (vibrant red `#D80000`) |
| 02 | `AppRoutes.addFirstFriend` | `/onboarding/add-first-friend` | `AddFirstFriendScreen` | `add_first_friend_screen.dart` | Own `#PIN` copy, 8-slot waiting grid, skip to home |
| 03 | `AppRoutes.home` | `/home` | `WalkieHomeScreen` | `walkie_home_screen.dart` | Walkie-talkie home with active friend backdrop & tactile PTT button |
| 04 | `AppRoutes.friendsDrawer` | `/friends` | `FriendsPinDrawerScreen` | `friends_pin_drawer_screen.dart` | Search, settings link, profile + `#PIN` copy, add friends, friend list |
| 05 | `AppRoutes.lockedPreview` | `/live-activity-preview` | `LockedScreenActivityScreen` | `locked_screen_activity_screen.dart` | **In-app preview** of locked-screen Live Activity card (not native OS ActivityKit) |
| 06 | `AppRoutes.settings` | `/settings` | `SettingsScreen` | `settings_screen.dart` | Menu rows, permission toggles, server URL override & Demo Mode toggle |
| 07 | `AppRoutes.signIn` | `/auth/select` | `SignInSelectionScreen` | `sign_in_selection_screen.dart` | Apple / Google / TikTok (demo-labeled) + email/phone entry |
| 08 | `AppRoutes.emailPhoneAuth` | `/auth/contact` | `EmailPhoneAuthScreen` | `email_phone_auth_screen.dart` | Email/phone segmented tabs, validation, country notice modal |
| 09 | `AppRoutes.addFriendPin` | `/friends/add` | `AddFriendPinScreen` | `add_friend_pin_screen.dart` | Auto-hyphen `XXX-XXX` `#PIN` input, lookup preview, send request, copy/share |
| 10 | `AppRoutes.incomingRequest` | `/requests` | `IncomingFriendRequestScreen` | `incoming_friend_request_screen.dart` | Pending incoming friend request list with accept/decline |
| 11 | `AppRoutes.liveCall` | `/call` | `ConnectingLiveCallScreen` | `connecting_live_call_screen.dart` | Connecting & live WebRTC call screen with pull-down-to-ghost gesture |
| 12 | `AppRoutes.friendOptions` | `/friends/options` | `FriendOptionsMuteSheet` | `friend_options_mute_sheet.dart` | Flag/report, block, and timed mute / DND controls (friend or everyone) |
| 13 | `AppRoutes.enterAge` | `/onboarding/age` | `EnterAgeScreen` | `enter_age_screen.dart` | One-time age gate (`<13` blocked, `13–17` teen mode notice, `18+` adult) |
| 14 | `AppRoutes.editProfile` | `/settings/profile` | `EditProfileScreen` | `edit_profile_screen.dart` | Avatar color/emoji picker, display name editor, `#PIN` display |
| 15 | `AppRoutes.powerMoves` | `/settings/power-moves` | `PowerMovesScreen` | `power_moves_screen.dart` | Lock-screen talk, pull-down-to-ghost, live speaker, timed mute, PIN share toggles |
| 16 | `AppRoutes.legalStuff` | `/settings/legal` | `LegalStuffScreen` | `legal_stuff_screen.dart` | Terms, Privacy, Community Guidelines, ephemeral WebRTC voice guarantee |
| 17 | `AppRoutes.sendFeedback` | `/settings/feedback` | `SendFeedbackScreen` | `send_feedback_screen.dart` | Topic chips, feedback message, optional diagnostics toggle |
| 18 | `AppRoutes.dangerZone` | `/settings/danger-zone` | `DangerZoneScreen` | `danger_zone_screen.dart` | Log out confirmation & typed-confirmation account deletion modal |
| 19 | `AppRoutes.verifyOtp` | `/auth/verify` | `VerifyOtpScreen` | `verify_otp_screen.dart` | 6-digit OTP entry with auto-advance boxes, resend timer, and `devOtp` hint |

---

## Known Limitations & ₹0 Roadmap

The current codebase is a complete local/MVP implementation designed for a ₹0 budget. Before public production launch, address the following:

1. **Real OAuth provider verification:** `POST /api/auth/oauth` is a dev/test-only demo exchange (`ENABLE_DEMO_OAUTH`). Production requires verifying real Apple, Google, and TikTok ID/identity tokens server-side.
2. **SMS & email OTP delivery provider:** `POST /api/auth/request-otp` generates and stores salted SHA-256 OTP hashes, but does not send real emails or SMS messages. Integrate an SMTP/email API (e.g. Resend/SES) and SMS gateway (e.g. Twilio/MSG91) before disabling `DEV_RETURN_OTP`.
3. **Self-hosted `coturn` TURN server:** Only free Google STUN servers (`stun:stun.l.google.com:19302`, `stun:stun1.l.google.com:19302`) are configured by default. Symmetric NATs/restrictive carrier networks need a self-hosted `coturn` relay (`TURN_URL`, `TURN_USERNAME`, `TURN_CREDENTIAL`), which is also important for **teen mode IP privacy** (STUN exposes direct peer IP addresses via ICE candidates).
4. **Push notifications (FCM / APNs PushKit):** Signaling relies on an active Socket.IO WebSocket connection. Waking killed or backgrounded devices for incoming PTT bursts and live calls requires FCM (Android) and APNs / PushKit VoIP pushes (iOS).
5. **Native iOS Live Activities & Android foreground audio service:** Screen `05` (`LockedScreenActivityScreen`) is explicitly labeled as an **in-app live activity preview**. Real lock-screen controls require native iOS `ActivityKit` / WidgetKit extensions and an Android foreground microphone/audio service.
6. **Secure token storage (`flutter_secure_storage`):** `mobile/lib/services/storage_service.dart` currently stores the bearer session token in `shared_preferences` (unencrypted on rooted/compromised devices). Migrate token storage to `flutter_secure_storage` (iOS Keychain / Android Keystore).
7. **Android release signing keystore & iOS signing:** `mobile/android/app/build.gradle.kts` currently uses debug signing for the `release` buildType. Configure a production upload keystore (kept out of version control) and Apple distribution certificates.
8. **Persistence & multi-instance scaling:** `JsonStore` is an atomic single-process JSON file store and rate limiters are in-memory bounded `Map`s. For multi-instance horizontal scaling, migrate persistence to SQLite/PostgreSQL and rate limiting / Socket.IO presence to Redis.
9. **Local permission & Power Move toggles:** In `SettingsProvider`, permission toggles (`mic`, `notif`, `bg`) and Power Move flags persist preferences locally in `SharedPreferences`; runtime OS microphone capture happens via `flutter_webrtc`'s `getUserMedia`.
