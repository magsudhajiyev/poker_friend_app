# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# Poker Friend - Project Documentation

## Overview
Flutter/Dart poker hand logging application with Firebase backend, club management, dealer-assisted voice logging, and real-time WebSocket sync. Allows users to track poker hands, sessions, statistics, opponents, and bankroll.

**The app is LIVE** (v2.1.0+14 submitted to Google Play on launch night 2026-07-24; iOS submission pending). Current working version: 2.2.2+30 (pubspec; 2026-11-20: Sign in with Apple fix + Range Read behind flag `range_read`. Earlier 2.2.0+28, 2026-11-12 release: "Log a hand" single-hand logging behind flag `single_hand` + tour/paywall analytics fix — see Key Feature 1c). Previous: 2.1.9+27 (2026-11-06: dead button / dead small blind per TDA Rule 34 in hand logging + export, iOS push entitlement fix). Earlier: 2.1.5+19 (Engagement notifications: coach-voiced streak-saver + send-time scheduler, prefs, admin dashboard; flag `engagement_notifications` = admin-only. Plus 2.1.4+18 Daily Challenge leaderboard). **On `main` (2026-10-21): authored solver game-tree Daily Challenge — 5 hands/day, pot-weighted accuracy scoring, casual coach commentary (flag `daily_challenge` = admin-only; Firestore rules + `validateLeaderboardEntry` deploy still pending) — see Key Feature 18c.** **On `main` (2026-10-25, bumped 2.1.5+20): Daily Challenge REPLAYS (tier-gated past-day practice, unranked), hard-paywall value-proposition "free trial" screen, onboarding username-always-asked fix + demo→info-screen step, leaderboard skippable-username prompt — see Key Feature 18d + diary 2026-10-25.** **On `main` (2026-11-01, bumped 2.1.7+22): Easy hand logging (admin flag `easy_hand_logging`: fold tick w/ 4s undo, flag-a-hand + later recall, hand completeness levels with stats applied once at promotion, stack-timeline pending segments; live insights behind `live_insights`), Daily Challenge hardening (create-only leaderboard rules, local-day/DST fixes, cross-device streak merge, offline play block — NOT deployed), super-admin preview of upcoming days, `build_tree.js` limp-spine fix.** Post-launch work is queued in `ROADMAP.md` — check it before planning any change.

---

## Commands

```bash
# Run on iOS simulator (iPhone 16 Pro, iOS 18.5 runtime required)
flutter run

# Run all tests
flutter test

# Run a single test file
flutter test test/services/stats_calculator_test.dart

# Run tests by name pattern
flutter test --name "VPIP"

# Lint / static analysis
flutter analyze

# Check hardcoded design values (must not increase before committing UI work)
python3 tool/design_lint.py

# Auto-replace exact token matches
python3 tool/design_lint.py --fix

# Regenerate l10n classes after editing .arb files
flutter gen-l10n

# Clean build artifacts
flutter clean && flutter pub get

# Cloud Functions (run from functions/)
npm run build            # tsc compile
npm test                 # build + node --test test/*.test.js (pure CF logic)
npm run logs             # firebase functions:log
# Deploy BY NAME only. Do NOT run `npm run deploy` (full deploy): three
# speaker-enrollment functions live in prod but not in this repo, and a full
# deploy tries to delete them.
firebase deploy --only functions:<functionName>

# Deploy Firestore rules (editing firestore.rules alone does nothing live)
firebase deploy --only firestore:rules

# Firestore rules tests on the local emulator (needs Java 21+, Node 20+; never touches prod)
cd test/rules && npm install
firebase emulators:exec --only firestore --project demo-rules-test "npm test"   # all *.rules.test.js (leaderboard, social_tier)

# Web-dashboard parity goldens (Dart is the contract for the TS port in final-table-web; see test/web_parity/README.md)
flutter test test/web_parity/generate_goldens_test.dart                   # fails with stale:/missing:/orphaned: if out of date
UPDATE_GOLDENS=1 flutter test test/web_parity/generate_goldens_test.dart  # regenerate after changing stats/leak/range/export logic

# Authored Daily Challenge tree: solver sheet export -> JSON -> Firestore (run from tool/gto_export/, see README-tree.md)
node build_tree.js --sheet <SHEET_ID> --hero 99 --id lj-btn-ts9c4d-99 --out tree.local.json   # review
node build_tree.js --sheet <SHEET_ID> --hero 99 --id lj-btn-ts9c4d-99 --upload                # write authored_spots/{id}
```

---

## Project Rules
- **Language of answers**: Write all answers and results to the user in ASD-STE100 Simplified Technical English. Use short sentences. Use the active voice. Use simple approved words. Give one instruction for each sentence.
- **DO NOT push to git unless explicitly asked by user**
- **DO NOT commit unless explicitly asked by user**
- **Authoritative docs**: `BUG_TRACKER.md` (live status of hand-logging bugs + features in flight), `test/HAND_LOGGING_SPEC.md` (hand-logging behaviour spec + bug diagnoses), `POKER_SEATING_RULES.md` (seating/dead-button rules), `ROADMAP.md` (post-launch work queue incl. HARD Aug 31 2026 Play Billing deadline + deferred security fixes), `SECURITY_AUDIT_2026-07-23.md` (audit findings + per-item status), `BACKLOG.md` (triaged product backlog with stable B#/U#/F#/M#/G# IDs). Check these before touching hand-logging code, and check ROADMAP.md before planning any update.
- **`marketing/` folder**: `MARKETING_MASTER.md` is the single-file source of truth for the marketing agent; video scripts and prompts live alongside it. Not app code.
- **Web parity contract**: `stats_calculator`, `leak_extractor`, `leak_engine`, `board_texture`, `flop_strength`, the pure parts of `range_grid_service`, `pokerstars_export_service` and `csv_export_service` are ported to TypeScript in `final-table-web`. After ANY change to these files, regenerate the goldens (see Commands) and copy `test/fixtures/web_parity/{hands,sessions,expected}` to `final-table-web/src/core/__fixtures__/`.
- **`docs/` folder**: reference docs (`ARCHITECTURE.md`, `SERVICES.md`, `SCREENS.md`, `NAVIGATION.md`, `STATE.md`, `DESIGN_SYSTEM.md`, `SUBSCRIPTIONS.md`, `GLOSSARY.md`) plus feature specs — **`docs/social-feed-spec.md` is the decision record for the social feed** (D1–D11); any feed/follow change must respect it.
- Always check `/diary` folder for previously solved bugs before implementing fixes. Treat every entry there as authoritative documentation of the current behaviour — respect it and do not break it. **In particular, `/diary/2026-07-15-in-app-tour-complete-reference.md` is the canonical reference for the in-app tour flow: any change touching onboarding, guided overlays, tour phases, `OnboardingState`, `guided_hand_overlay`, `onboarding_tour`, or the screens the tour highlights (home, session details, poker hand, session end) must preserve the behaviour documented there.**
- Create diary entry after user confirms a fix
- Never commit debug logging, unnecessary files, or unstabilized code
- Wait for user confirmation before any git operations
- **After work is done and branch has been pushed: open a PR targeting `main`** (the remote default and active integration branch). NOTE (2026-10-21): the old "target `design_v2`" rule is retired — `design_v2` is stale (73 commits behind `main`); `main` is where all recent work merges.
- **Responsive Design (CRITICAL)**: All UI sizing, spacing, padding, font sizes, and layout dimensions MUST be responsive across different device sizes. Do NOT hardcode pixel values that only work on one device (e.g., iPhone 16 Pro). Use `MediaQuery`, `LayoutBuilder`, `FractionallySizedBox`, `Flexible`, `FittedBox`, relative sizing, or screen-fraction-based calculations to ensure the app looks correct on iPhone 11, iPhone 13, iPhone 16 Pro, and various Android devices. When implementing Figma designs, treat pixel values as reference for proportions, not absolute values.

---

## Development Environment

Full machine setup (tool versions, keystores, step-by-step install) lives in `SETUP.md`.

### CRITICAL: Flutter Version Constraint
- **Flutter 3.38.10** — DO NOT upgrade to 3.41.x (Firestore write performance regression)
- **Dart**: 3.9.x (bundled with Flutter 3.38.10)
- **Xcode**: 27.0 (Swift 6.4) — 26.3 is no longer installed on the dev Mac. Xcode 27 forced `purchases_flutter` 10.x (see below)
- Monitor Flutter releases for the Firestore regression fix before upgrading
- See `diary/2026-03-29-flutter-firestore-regression-fix.md` for full details

### iOS Simulator
- Runner iOS deployment target: **15.5** (raised from 13.0, commit 3aaabf4)
- Use **iOS 18.5** runtime (Flutter 3.38 does not support iOS 26 simulators)
- iPhone 16 Pro simulator with iOS 18.5 runtime
- Download runtime via Xcode → Settings → Platforms → iOS → Get
- iOS 18.5 and iOS 26.1 runtimes coexist fine

### Android
- Physical device via USB debug
- Debug keystore SHA1: `9F:26:C7:87:7E:4E:AA:DE:7D:BF:03:37:96:BA:27:3D:52:9F:BA:60`
- Original new laptop keystore backed up as `~/.android/debug.keystore.new-laptop-backup`
- **Pending**: Register old keystore SHA-1 in Firebase Console for Google Sign-In

### Dependency Version Policy
- All dependencies pinned to Flutter 3.38-compatible versions (see pubspec.yaml)
- When upgrading Flutter, ALL Firebase/plugin dependencies must be upgraded together
- Key version constraints: cloud_firestore ^5.5.0, firebase_core ^3.8.0, purchases_flutter **10.15.2 pinned** (bundles RevenueCat iOS 5.94 — every 9.x release pins RevenueCat iOS 5.67, which fails to compile on Xcode 27 / Swift 6.4 (`PaywallColor` redeclaration); 10.x also moves Android to Play Billing 8.3, minSdk 23 — app is 24)
- API differences exist between old and new versions (positional vs named params) — see diary entry
- RevenueCat SDK calls are isolated in `lib/services/revenuecat_client.dart` — a future purchases_flutter bump should only touch that file (see Subscription section)

---

## Architecture

### Tech Stack
- **Frontend**: Flutter/Dart (300+ Dart files)
- **Backend**: Firebase (Firestore, Auth, FCM, Cloud Functions in `functions/`) + FastAPI backend (Render)
- **Local Storage**: SQLite (sqflite, DB schema v22; v21 = hands.bbSeat/sbSeat/smallBlindDead, v22 = sessions.sessionType) + SharedPreferences
- **Real-time**: Socket.IO WebSocket + Firestore Snapshot listeners
- **Voice Recognition**: Deepgram ASR via backend "Dealer Brain" endpoint
- **Payments**: RevenueCat SDK
- **State Management**: StatefulWidget pattern (no Provider/BLoC/Riverpod — **exception**: the dealer voice pipeline uses `flutter_bloc` via `lib/features/dealer_voice/cubit/`)
- **Localization**: Flutter's built-in `gen-l10n` system; `.arb` files in `lib/l10n/`; 11 locales: EN, DE, ES, FR, IT, PT, RO, RU, PL, SK, UK. Use `AppLocalizations.of(context)` — never hardcode UI strings. When enumerating locales, list `lib/l10n/app_*.arb` dynamically — don't trust hardcoded lists.
- **Note**: the Cloud Functions codebase is `functions/` (own `package.json`); there is no root Node project.

### Cloud Functions (`functions/src/index.ts`)
Node 20 / TypeScript, firebase-functions v7. Deploy each function by name (see Commands — never a full `functions` deploy). Current functions:
- `sendPushNotification` — FCM push on `user_notifications` doc create
- `sendClubNotification` — topic-based FCM to all club members
- `grantFreeMonthOnSignup` — launch promo: RevenueCat promotional Pro month on `users/{uid}` create, gated by `app_config/promotions.freeMonthOnSignup`
- `cleanupOldTokens` — daily scheduled FCM token cleanup
- `sendTrialReminders` — hourly trial-ending reminders (hard paywall trial)
- `deleteLeaderboardDataOnUserDelete` — GDPR: v1 auth `onDelete`, removes the user's leaderboard entries (uses the `entries.uid` collection-group index)
- `expireStaleStreaks` — nightly; expires leaderboard streaks that were not extended
- Shared pure CF logic lives in separate modules (`functions/src/daily_accuracy.ts`, `local_day.ts`); Dart/TS scoring parity is pinned by `test/fixtures/daily_scoring_cases.json`
- `notifyFollowersOnSessionStart` — social feed: one FCM topic message (`live_{userId}`) on `feed_sessions` create — no per-follower fan-out
- `revenuecatWebhook` — mirrors subscription tier onto `users/{uid}` (`subscriptionTier` + `subscriptionTierExpiresAt`) by re-fetching the subscriber from the RC REST API on every event; Firestore rules use the mirror to gate paid features (rules can't see RC entitlements)
- `coachSpeech` — Daily Challenge neural coach voice: ElevenLabs TTS proxy (key in Secret Manager `ELEVENLABS_API_KEY`, never in the app), Firebase-Auth-gated, caches MP3s in Storage keyed by sha256(voiceId|coach|text) with download tokens; persona→voice casting lives server-side (deployed 2026-10-14)
- `validateLeaderboardEntry` — Daily Challenge leaderboard trust-but-verify: `onDocumentCreated` on `leaderboard_daily/{dayKey}/entries/{uid}`, re-derives `score`/`scoreKey`/`perfect` from the submitted `verdicts` (c=1, o=0.5, else 0) and overwrites them if the client lied. Rules only shape-check; this CF is the score authority. ALSO reconciles the engagement-notification reward (a new entry = user played → stamps the most recent unconverted `notification_events` doc's `convertedWithin2h`).
- `scheduleEngagement` — engagement notifications send-time scheduler: hourly `onSchedule`, TWO windows per user — MORNING (fixed 10:00 local: `dc_today_ready` before they'd play + `lb_milestone` streak-celebration) and EVENING (their `activeHourUtc`−1 local: `dc_streak_risk` + `re_engage`) — so a daily player who plays early is still reached (the old single evening window missed them). Guardrails + ~10% holdout. Requires `notif.activeHourUtc` (set by web cron `cron-send-times`). Admin test hook: `notif.debugForceSend=true` forces one push next run (bypasses holdout/window/dedup, self-clears). Deployed 2026-10-16, windows reworked 2026-10-21. Deployed 2026-10-15 (deploy by name — `firebase deploy --only functions:validateLeaderboardEntry` — because three speaker-enrollment functions live in prod but not in this repo; a full `functions` deploy would try to delete them).

### Data Flow
1. User logs hand actions during gameplay
2. Actions saved to HandRecord with player stacks
3. On hand completion:
   - Saved to Firebase (`poker_sessions/{sessionId}/poker_hands`)
   - Saved to local SQLite (backup)
   - User stats updated **incrementally** via atomic transactions (not recalculated)
   - Opponent stats updated **incrementally** (only saved opponents)
4. Dual storage: ALL writes go to both Firebase and local storage

### API Endpoints
- **Backend**: `https://poker-friend-engine.onrender.com/api/v1`
- **Hand Analysis**: `/api/v1/analyze-hand` (deployed)
- **Session Analytics**: `/api/v1/analytics/sessions` (not deployed yet)
- **Speech**: `/api/v1/speech/transcribe-brain` (Deepgram via backend)
- All API calls require `X-API-Key` header

### Environment Configuration (`.env`)
Loaded at startup via `flutter_dotenv`. Required keys: `SONIOX_API_KEY`, `REVENUECAT_IOS_API_KEY`, `REVENUECAT_ANDROID_API_KEY`, `RESEND_API_KEY`, `AI_API_KEY`, `WEBSOCKET_SERVER_URL`, `API_SERVER_URL`, `ENVIRONMENT`; optional `POSTHOG_API_KEY` (analytics silently disabled without it). Access via `EnvConfig.*` (never `dotenv.env` directly).

### Subscription Tiers (RevenueCat)
**Play Billing 8 migration SHIPPED 2026-08-05** (`purchases_flutter` 8.11.0 → ^9.15.1, bundles `com.android.billingclient:billing:8.0.0` — required for Play updates after Aug 31 2026). Unit tests + Gradle build verified; **on-device sandbox matrix NOT yet run** (all 6 packages, restore, cancel-and-repurchase override, external cancellation on resume, promo entitlement) — run it before the next store release. **Even more important since the 2026-10-21 bump to `purchases_flutter` 10.15.2** (Billing 8.3 on Android, RevenueCat iOS 5.94).

The subscription code is split into three layers (keep it that way):
- `lib/services/subscription_service.dart` — orchestration + cached state; the API the app calls
- `lib/services/revenuecat_client.dart` — the ONLY place `Purchases.*` is called (`LiveRevenueCatClient`); returns app-owned value types (`TierEntitlements`, `PurchaseOutcome`) so SDK version differences are absorbed here. Tests inject `FakeRevenueCatClient` via `SubscriptionService.debugSetClient()`
- `lib/services/subscription_logic.dart` — pure tier/override/package-resolution functions (no SDK, no static state); package-ID constants (`kPkg*`) live here and must match the RevenueCat dashboard. Pro uses the standard `$rc_monthly`/`$rc_annual` identifiers; Elite/Club use custom ones

Launch promo: new sign-ups can receive a free Pro month as a RevenueCat **promotional** entitlement (admin-toggled in User Management). `TierEntitlements.proIsPromotional`/`proExpirationIso` carry this; promo expiry notifications fire 1 day before.

Four tiers — check via `SubscriptionService`:
- **Free**: 10 hands/session, 5 opponents, 30-day session history
- **Pro** (`isPro`/`isPremium`): 50 hands/session, 30 opponents, 90-day history
- **Elite** (`isElite`/`isPremium`): unlimited everything, AI analysis, all history
- **Club** (`isClub`/`isPremium`): like Elite + club creation rights (owner pays; club members operate freely regardless of their own tier)

Feature gates live in `lib/services/free_tier_limits.dart` (hand/opponent caps) and `lib/services/feature_flag_service.dart` (remote Firestore flags for `training_drills`, `ai_hand_analysis`, `leak_detector`, `daily_challenge`, `engagement_notifications`, `hard_paywall`, `easy_hand_logging`, `live_insights`, `paid_nudges`, `single_hand`, `range_read`; modes incl. `admin_only`). Use `FreeTierLimits.showHandsLimitDialog()` / `PaywallScreen.show()` for upgrade prompts.

**Partner grants** (`lib/services/partner_grant_service.dart`): super-admin can grant users a free tier (Pro/Elite/Club) with expiry (1 week / 1 month / 3 months). `partnerTier` getter returns `null` for expired grants client-side; `init()` awaits the first Firestore snapshot (3s timeout) and must be `await`ed in sign-in paths (not `unawaited`) or the user briefly appears free-tier. Admin UI: `lib/screens/admin/partner_grants_screen.dart`. See `diary/2026-07-08-partner-grants-system.md`.

### Caching Pattern (`lib/services/app_data_cache.dart`)
`AppDataCache` is a static dirty-flag cache. Screens serve from cache if clean; write points (`saveHand`, `endSession`, bankroll/opponent changes) call `markHomeDirty()` / `markSessionsDirty()` / etc. **Always call the appropriate `mark*Dirty()` after any write** or the next screen visit will show stale data.

### Error Presentation
**Never** show `e.toString()` to users. Always use `UserFacingError.message(e)` (`lib/utils/user_facing_error.dart`) which maps network errors, Firestore permission errors, HTTP status codes, and intentional `throw 'human string'` patterns to localized messages.

### Logging
`LoggerService` (`lib/services/logger_service.dart`) writes to a local file, Crashlytics breadcrumbs, and Firebase Analytics. Log level controlled remotely via Firebase Remote Config. Use `LoggerService.log(level, tag, message)` — not `print()`.

---

## Design System

### Two Coexisting Themes
The app has two themes. **Modern Dark (AppTheme)** is used in all newer screens. **Legacy (PokerFriendTheme)** exists in older screens being phased out.

### Modern Dark Theme (AppTheme) — Primary
- **Primary**: Teal `#62E3BC`
- **Secondary/Buttons**: Cyan/Mint `#89F1EC`
- **Tertiary/Section Headers**: Lime `#87ED81`
- **Background**: Paper `#02050B`, Surface `#101115`
- **NavBar**: `#1E1E1E`
- **Text**: White (primary), Mint `#D3FFFD` (secondary), `#8C8C8C` (disabled)
- **Progress Bar**: `#54E98A` → `#66D9CC` gradient
- **Separator**: `#1C1F21`
- **Glassy Card Base**: `#546165` at 74% opacity

### Fonts
- **IBM Plex Sans** — Primary body/UI text (Google Fonts)
- **Roboto Mono** — Numbers, chart labels, monetary values
- **Familjen Grotesk** — Bankroll display amount

### Typography (AppTypography in `lib/design_system/constants/typography.dart`)
- Section headers: 12px w600 uppercase, lime green, letterSpacing 1.0
- Page titles: 28-32px w600-700, letterSpacing -0.5
- Body: 14-17px w400, height 1.44
- List rows: 17px w500 (label) / w400 (value)
- Buttons: 17px w600, letterSpacing -0.43
- Monetary large: 38px w700 Roboto Mono
- Bankroll: 40px w600 Familjen Grotesk

### Spacing (AppSpacing in `lib/design_system/constants/spacing.dart`)
- xxxs=4, xxs=8, xs=12, sm=14, md=16, lg=18, xl=24, xxl=28, xxxl=32
- bottomPadding=120 (nav bar clearance)

### Border Radius (AppDecorations in `lib/design_system/constants/decorations.dart`)
- card=12, button=60, navBar=70, pill=40, modeCard=24

### Effects
- Blur light: 45px (glassy cards via BackdropFilter)
- Blur heavy: 132px (gradient backgrounds)
- Glassmorphism: BackdropFilter + white 10% border + semi-transparent bg

### Reusable Components (`lib/design_system/components/`)
- **GlassyCard** — blur 45, border white 10%, radius 12, padding 16x18
- **PrimaryButton** — white bg, radius 60, padding 32x14, black text
- **GlassyIconButton** — white 10% bg, blur 2, circle, 38px default
- **HomeHeader** — gradient black→teal, elliptical glow, dark pill container
- **SectionHeader** — lime uppercase 12px w600
- **GradientBackground** — teal ellipse 595x727 at (-98,-148), blur 132
- **PillLabel** — white 20% bg, radius 40
- **AvgBadge** — mint bg, radius 140
- **InfoCard** — surface #101115, radius 16, black border
- **StatListRow** — padding 4x8, space-between layout
- **ListSeparator** — 1px #1C1F21
- **GradientDivider** — 1px white opacity gradient [10%,30%,10%]
- **CalendarPicker** — glassy card with day cells, green accent
- **ConfirmDialog** (`modals/confirm_dialog.dart`) — **MANDATORY for ALL delete/destructive confirmation modals**. Style: blurred backdrop (sigmaX/Y 8, black 45% overlay), white card radius 24, padding 24, header row [title 15px w600 black | grey X close], body 15px w400 #B9B9B9, two pill buttons (outlined Cancel + solid-colour action). Use via `ConfirmDialog.show(context, title:, message:, confirmLabel:, onConfirm:)`. Never use `AlertDialog` or custom inline implementations for delete confirmations.

### Design System Unification Status
See `lib/design_system/README.md` for the full phase plan. **Phase 1 + 2 are DONE** (mechanical token replacements, zero visual change). **Phase 2b + 3** remain and require design judgment. Before committing any UI work: run `python3 tool/design_lint.py` — the hardcoded-value count must not increase.

Top offenders still to migrate (Phase 4): `dealer/dealer_table_screen` (158), `poker_hand_screen` (154), `home_screen` (141), `player/player_session_screen` (113).

### Legacy Theme (PokerFriendTheme) — Being Phased Out
- Purple `#AB9FF2` based, Material 3 enabled, Roboto font
- Used in some older dialogs and components

---

## Key Features

### 1. Hand Logging (Full Tracking)
- Log every action for every player across all streets
- Track: player seat, action type, amount, stack size, street
- Support: fold, check, call, bet, raise, all-in
- Track board cards (flop, turn, river)
- Track hole cards (hero only by default)
- Track showdown data
- Support chopped pots (multiple winners) and side pots
- Undo last action with full state restoration
- Navigation confirmation dialog prevents accidental data loss

### 1b. Live Scouting Mode
- Opt-in setting (`SkipHandScoutingService`, gated behind the `training_drills` feature flag): when the hero folds preflop, the logger enters scouting mode — keep logging opponents' real preflop actions (type-only, no bet sizes) and finish the hand early
- Saved as a preflop-only record with `isScouted: true`; feeds **opponent** stats (incl. winner → Showdown stat) but hero stat gating is split so scouted hands don't distort hero postflop stats
- Entry points: `poker_hand_screen.dart` `_scoutingMode` / `_finishScoutedHand`

### 1c. Log a Hand — single-hand logging (feature-flagged: `single_hand`, 2.2.0)
- Third card under + (`LoggingModeSelectionScreen`, hidden during the tour): full-height setup sheet (`lib/widgets/single_hand/`) → `PokerHandScreen` single mode (throw-away table, built on recall mode: `_throwawayTable` = recall || single) → result sheet. Spec + decisions: `docs/features/single-hand-logging.md`; diary `2026-11-12-single-hand-logging.md`.
- Hands are saved into a **hand group** = a session doc with `sessionType: 'hand_group'` (`SingleHandService`; joins the latest group when < 12 h old, same game type, same cash blinds, under the tier cap). Every hand reader works unchanged.
- **Single hands never update stats** (hero/opponent stats, range grid, Leak Detector, bankroll, `session_results`, play time) — selection bias. `getAllSessions`/`getUserSessions` hide hand groups unless `includeHandGroups: true` (Session History, opponent hand list, opponent shown-cards range pass it). Any new session aggregate must keep them out.
- Seat names: hero = nickname, villains = position labels unless the player picked a real opponent on the table (`SingleHandService.mergeNames`).
- Stack field has a unit (tournament Chips|BB, cash $|BB) + guard; spread Same/Near/Similar rolled once at Start. Wheels = design-system `AppWheelPicker` (reports on scroll end).

### 2. Individual Session Tracking (Quick Logging)
- Quick profit/loss tracking without full hand details
- Records: start time, end time, profit/loss, session name
- Does NOT update hand-based stats (VPIP, PFR, etc.)

### 2b. Post-Session Summary Card (`lib/widgets/session_summary_card.dart`)
- Shareable PNG card shown after ending any session (full or quick logging)
- Shows: session name, game type badge, duration, net P/L, hands played, biggest pot, best/worst hand
- **Cash**: Net P/L = `finalStack - totalBuyIn` (both in currency)
- **Tournament**: Net P/L = `prizeWon - totalBuyIn` from `SessionEndBankrollSheet` result (NEVER use chips - money). Also shows placement (e.g., "11th / 28"), prize won, and net profit
- **Biggest pot**: Cash shows currency; Tournament shows BB equivalent (`biggestPot / biggestPotBB` where `biggestPotBB` is the BB level when the biggest pot occurred). **Selection is BB-relative for tournaments** (`PokerSessionManager.updateBiggestPot`): pots are compared as `pot / currentBB`, NOT absolute chips — blind levels grow ~100x across an MTT, so absolute comparison let a late 7 BB pot displace an early 317 BB pot (bug 2026-08-04). Cash keeps absolute comparison. `biggestPotBB` is persisted on the session doc.
- **Best/worst hand**: Uses pot-to-stack ratio (`pot / heroPreHandStack`) for meaningful cross-blind-level comparison. Falls back to "Hand #N" when hole cards not entered
- `SessionSummaryData` is the data class; `SessionSummaryCard.show()` displays it as a dialog
- Card is captured via `RepaintBoundary` for PNG sharing
- Three code paths call `_showSessionSummary()`: `_stopSession()`, `_handleNavigationAttempt('save')`, `_endSessionFromGate()`
- Debug test button on Profile screen dev tools for quick iteration

### 3. Statistics Tracking (7 Core Metrics)
All stats use **incremental atomic updates** (O(1)) with opportunity-based denominators:

| Metric | Counter | Denominator | Notes |
|--------|---------|-------------|-------|
| VPIP | vpipCount | totalHands - walksCount | Excludes blind posts & walks |
| PFR | pfrCount | totalHands - walksCount | Preflop raises only |
| 3-Bet | threeBetCount | threeBetOpportunity | The 2nd **voluntary** raise preflop (open=1st voluntary raise, 3-bet=2nd). Blinds are NOT an open. |
| Fold-3Bet | fold3betCount | facing3BetCount | Opened (1st voluntary raise), the 2nd voluntary raise (a 3-bet) happened, player folded |
| C-Bet | cbetCount | cbetOpportunity | Flop bet as last pre-aggressor |
| Steal | stealCount | stealOpportunity | CO/BTN/SB with unopened pot |
| Check-Raise | checkRaiseFlopCount | checkRaiseFlopOpportunity | Flop only |

Additional: Win Rate = wonHands / handsPlayed, AF = pfrCount / (vpipCount - pfrCount)

Position-specific breakdowns tracked for: handsPlayed, vpipCount, pfrCount, threeBetCount

#### Session Financial Statistics (from `session_results`)
Statistics screen shows 3 sections — **General**, **Cash**, **Tournament** — computed on-the-fly from `session_results` documents:

**General**: Sessions, Total Time, Avg Session (from `user_stats`), Total Buy-In, Total Cash-Out, Net Profit, Hourly Rate
**Cash**: Sessions, Total Buy-In, Total Cash-Out, Net Profit, Hourly Rate
**Tournament**: Sessions, Total Buy-In, Total Cash-Out, Net Profit, Hourly Rate, ITM%, Avg Finish, Best Finish, ROI%, Final Tables (≤9), Avg Buy-In, Avg Field Size

Key formulas:
- Cash-Out (cash): buyIn + profit | Cash-Out (tournament): prizeWon
- Hourly Rate: netProfit / (totalMinutes / 60)
- ROI%: (cashOut - buyIn) / buyIn × 100
- ITM%: prizeWon > 0 count / tournament sessions × 100

Records without `buyInAmount` (old data) are excluded from financial stats.

### 4. Play Style Detection (`lib/services/play_style_detector.dart`)
Classifies based on VPIP, PFR, 3-bet%, AF thresholds:
- **Maniac**: VPIP≥40%, PFR≥20%, gap≤15%, 3-bet≥12%, AF≥4
- **LAG**: VPIP>25%, PFR>18%, gap≤8%, 3-bet≥7%, AF≥3
- **TAG**: VPIP 15-22%, PFR 12-18%, gap 2-4%, 3-bet 6-10%, AF 2.5-3.5
- **Balanced**: VPIP 20-28%, PFR 17-22%, gap 2-5%, AF 2-4
- **Calling Station**: VPIP≥25%, PFR<10%, gap≥15%, 3-bet<3%, AF<1
- **Nit**: VPIP≤15%, PFR≤12%, 3-bet≤5%, AF≤2
- **Unknown**: ONLY when < 50 hands or zeroed stats. With a full sample the detector is total: specific branches first, then a coarse quadrant fallback (tight/loose at VPIP 22 × aggressive/passive at AF 2 or PFR/VPIP ≥ 0.6) — it must never return Unknown for ≥50 hands (bug 2026-08-04: home tile showed "762/50" for a profile no branch matched). Home tile renders `N/50` only when N < 50. Tests: `test/services/play_style_detector_test.dart` (includes an exhaustive no-holes sweep).

### 5. Opponent Tracking
- Automatically creates opponent profiles from logged hands
- Tracks same 7 metrics as user (only for saved opponents)
- Associates opponents with userId via `playerNames` + `playerIds` maps

### 6. Bankroll Management
- Track current bankroll and goals (SharedPreferences)
- Progress bar with animated fill
- Earnings chart with pinch-to-zoom (landscape, cumulative lines)

### 7. AI Hand Analysis
- Per-hand analysis via deployed API endpoint
- Analysis results cached per hand
- Subscription-gated feature (RevenueCat)

### 8. Club Management
- **Roles**: Owner > Admin > Dealer > Player
- **Club registration requires Club tier** — non-Club users see the paywall (pre-scrolled to Club card)
- Once a club exists, all members/dealers operate freely regardless of their own subscription tier
- Club tier is a "club creator license" — the owner pays, everyone else participates free
- Club registration flow (user submits request, admin approves)
- Member invitation via email + in-app notifications
- Multi-table event management with live rankings
- QR-based seat assignments (per-seat and per-table QR codes)

### 9. Dealer-Assisted Voice Logging
- Real-time speech recognition via Deepgram/Soniox
- Voice + manual action buttons coexist
- Speaker diarization for dealer voice locking
- Multi-layered transcript debouncing for echo prevention
- Rollback/undo for voice recognition mistakes
- Auto-starts on first hand, pause/resume toggle

### 10. Real-Time Sync
- WebSocket (Socket.IO) broadcasts actions to all players/spectators
- Event types: hand_started, action_logged, board_dealt, hand_completed, ranking_update
- Firestore Snapshot listeners as primary, WebSocket for fast broadcasting
- Fallback: Firestore-based rankings when backend unavailable

### 11. Training Drills
- GTO practice drills (gated by `training_drills` feature flag): open-raise/3-bet/blind-defend charts, Nash push-fold
- Engine/grading/data in `lib/services/drill_*.dart`; screens in `lib/screens/training/` (`drill_setup_screen`, `drill_table_screen`)
- Tests: `test/services/drill_*_test.dart`

### 12. Range Grid
- `RangeGridService` (`lib/services/range_grid_service.dart`) indexes hero hands into a 13×13 range grid; dedupe key `{sessionId}:{handNumber}` merges local SQLite and Firestore copies of the same hand; cloud backfill via `range_grid_cloud_backfill.dart`
- `primaryAction` is the hero's FIRST voluntary preflop action: `'allin' | 'raise' | 'call' | 'fold' | 'check'`. `'allin'` means an explicit jam only — an all-in CALL stays `'call'` (a call is never aggressive). Changing this classification requires bumping the backfill flag key (`range_grid_backfilled_vN`) so existing local indexes rebuild
- Grid cell colors are tokenized in `AppColors` (`rangeRaise`/`rangeCall`/`rangeFold`/`rangeAllIn`; check uses `accentPrimary`); all-in is hidden by default in the grid and chip-toggled

### 13. In-App Tour / Onboarding
- Guided first-hand tour lives in `lib/onboarding/` (`onboarding_tour.dart`, `guided_hand_overlay.dart`, `onboarding_state.dart`)
- Tour hands are NOT persisted (`OnboardingState.isGuidedHandActive` guard in save path)
- **Canonical reference: `diary/2026-07-15-in-app-tour-complete-reference.md`** — see Project Rules

### 14. Social Feed (ON HOLD — client code lives in git stash "social-feed-client-phases-1-3", deliberately NOT in the billing-update release; backend rules/CFs ARE committed and deployed. Spec: `docs/social-feed-spec.md`)
Follow other players and "rail" their shared sessions: delayed stack chart + hand replay, plus 48h recap cards. Key invariants (all from the spec's decision record — read it before changing anything):
- **Paid-only hard wall** (D9/D10): free users see no entry points; Firestore rules independently enforce via the tier mirrored on `users/{uid}` by `revenuecatWebhook`. Client checks are UX, not security.
- **1-hour lag** (D5/D6): presence is immediate; hands + stack lag via `visibleAt` stamps that rules enforce (`request.time >= visibleAt`). ⚠️ `FeedPublisher.lag` is currently `Duration.zero` **for testing only** — rules deliberately don't enforce a minimum, so this constant is the only privacy barrier. **Restore `Duration(hours: 1)` before any release.**
- **Sanitization is a privacy guarantee** (D11): `feed_sanitizer.dart` is pure functions (unit-tested in `test/services/feed_sanitizer_test.dart`); non-hero seats render as positions (BTN/SB/…) or `P{seat}`, real `playerNames`/`playerIds` stripped, non-hero showdown cards stripped in ALL modes, hero cards only in `cards` mode.
- **Client dual-write** (D6): `feed_publisher.dart` writes sanitized copies to `feed_sessions`/`feed_hands`/`feed_stack`; every method is best-effort (feed failures must never break gameplay).
- Per-session share modes: `off` / `no_cards` / `cards` (`FeedShareMode`), default from settings.
- Files: services `feed_sanitizer.dart`, `feed_publisher.dart`, `feed_service.dart`, `follow_service.dart` (follow graph: `follows/{follower}_{followed}`, `blocks/{blocker}_{blocked}`, FCM topic `live_{uid}` subscribe on follow); screens `lib/screens/social/` (feed, rail viewer, public profile, follows, find players); home entry `lib/widgets/live_now_strip.dart`.
- Phase 4 (bell-mute UI) + tier-mirror backfill for existing subscribers are outstanding — see MEMORY/ROADMAP before shipping.

### 15. Leak Detector (feature-flagged: `leak_detector`)
Frequency-based leak coaching over the player's own hand history. Design doc: `docs/features/leak-detector.md` — read it before changing bands/detectors. Three layers, all pure below the service:
- `lib/services/leak_extractor.dart` (phase 1) — per-hand fact extraction (hand map → `LeakHandFacts`); reuses `StatsCalculator` for spots it already detects — never re-derive tested detection logic
- `lib/services/leak_engine.dart` (phase 2) — frequency detectors + coach layer. A leak is a deviation from a healthy BAND, not a raw number; every detector has minimum samples (below them → "not enough data", never a verdict); every finding explains meaning/cost/fix + example hands. Money view is BB-normalized TOTALS (not per-hand rates on tiny n)
- `lib/services/leak_report_service.dart` — loads ALL user hands from Firestore and aggregates at read time (deliberately NO incremental counters — see stats double-counting history); excludes tutorial sessions, quick sessions, scouted hands. Returns `LeakReportBundle` (report + raw hands keyed by ref for "show me the hand" drill-through)
- Supporting pure helpers: `board_texture.dart` (flop texture classification), `flop_strength.dart` (hero flop strength labels)
- Screen: `lib/screens/leak_detector_screen.dart` (entry from Settings/"Menu" screen). Tests: `test/services/leak_detector_test.dart`, `test/services/flop_strength_test.dart`

### 16. DAU Heartbeat
`ActivityHeartbeatService` (`lib/services/activity_heartbeat_service.dart`) stamps `users/{uid}.lastActiveAt` (server timestamp) on sign-in and app foreground, throttled to once/hour via SharedPreferences. Fire-and-forget like FCM/analytics — must never break the app. The admin dashboard's daily cron counts these into `daily_stats` (dashboard lives outside this repo). Test: `test/services/activity_heartbeat_test.dart`.

### 17. LED Range Board (EXPERIMENTAL)
Physical 13×13 range display (ESP32 + WS2812B), firmware in `hardware/led-range-board/` (`led_range_board.ino`). `lib/services/led_grid_publisher.dart` encodes the range grid into a 1014-char hex payload (3 bytes/cell: raise/call/check/fold shares largest-remainder-normalized to 15, + intensity) and pushes over local HTTP. The wire spec stays 4-action even though the app tracks all-in separately — all-in jams count into the raise share (v0; v1 plan = Firebase RTDB). **Payload spec is shared with the .ino — keep both in sync.** Docs: `docs/features/led-board-live-range.md`, `led-board-gtow-import.md`. Test: `test/services/led_grid_publisher_test.dart`.

### 18. Daily Challenge (feature-flagged: `daily_challenge`)
Chess.com-style daily ritual: 5 preflop decisions on the drill table (RNG days; **authored game-tree days vary 1–10 decisions**, see 18c), graded move-by-move by a "talking" coach (typed-text bubble + verdict badge + haptic ladder), with streaks and a Wordle-style spoiler-safe share. The spot set is **identical for every user per calendar day** — `DailyChallengeService.configFor(date)` picks a weekday theme (stack depth/table size/format; ≤20BB days grade on Nash) and seeds the drill engine with `Random(yyyymmdd)`. Determinism contract: generic bots only, never the user's real opponents. Layers: `lib/services/daily_challenge_service.dart` (pure config/seed/verdicts/share), `lib/services/daily_challenge_store.dart` (SharedPreferences results + streak math; streak survives a pending today, breaks on a missed day), `lib/screens/training/daily_challenge_screen.dart` (intro/results host), challenge mode on `DrillTableScreen` (`rng` + `challengeDecisions` params), home-screen entry card. Each graded decision also offers **Show range** (engine `lastGradedContext` → pure `DrillRangeLookup.chartFor` mirrors the grader's baseline selection → `drill_range_chart_grid.dart` with the hero hand ringed) and a **speaking coach** with selectable **personas** (`coach_persona.dart`: Duke/Prof. Vega/Nova — original characters only, never real players; character leads wrap the reason, picker on the intro). The voice is **neural only** (no device-TTS fallback): `CoachVoiceService.speak(coachId:)` hits the `coachSpeech` CF (ElevenLabs behind Firebase Auth, Storage + on-device MP3 caching keyed by voiceId|coach|text), stays quiet on failure. Verdict is gated until the voice is ready (text+voice land together). One attempt counts per day; abandoning records nothing. The coach also **adapts its tone+depth to the player's experience tier** (beginner/intermediate/advanced): `coach_level_resolver.dart` resolves the tier from real play once the hand sample is meaningful, falling back to the onboarding "poker journey" self-report while the sample is thin (pure functions; the IO wrapper reads Firestore in the caller/CF). The AI teaching line per spot×coach×level comes from `daily_coach_lines_service.dart` (`DailyCoachLinesService.lineFor`, READS `daily_challenge_lines/{dayKey}`, falls back to persona templates on miss). Lines are generated out of band by `tool/gto_export/generate_feedback.mjs` (see 18e) and stored to `daily_challenge_lines/{dayKey}` (read-only to clients). No in-app upload, no Cloud Function trigger. Each persona renders as a 3D mascot still with a one-shot bounce/head-shake (`lib/widgets/coach_mascot.dart`, assets `assets/mascots/{persona}_{expression}.png`, vector painter fallback). Debug hooks: `CoachLevelResolver.debugOverride` (force a tier) and `DailyChallengeService.debugDayOffset` (shift "today") are in-memory, not persisted, and default to no-ops — the admin "Daily Challenge Tester" screen that drives them is kept out of the shipped tree on purpose. **Sound effects** (`ChallengeSoundService`, `assets/sounds/*.wav`): per-verdict cue at reveal (correct/ok/mistake) + a completion fanfare, own `sound_effects_enabled` toggle (default ON, independent of the coach-voice mute), fire-and-forget/no-throw, challenge-only. **Global leaderboard** (Phase 1, `LeaderboardService` + `leaderboard_screen.dart`, opened from a button on the intro/results): three boards — current streak (lists streak ≥ 1), today's run (score then `durationMs` speed), all-time best streak; top 100 + "your rank" via `count()`. **Automatic participation — no opt-in/opt-out/anonymous** (user-decided 2026-10-15; store/privacy risk accepted); name = `username` (routes to the username-setup screen first if unset). Best-effort dual-write to `leaderboard_daily/{dayKey}/entries/{uid}` + `leaderboard_streak/{uid}`, **skipped when `debugDayOffset != 0`**. The client `score` is advisory — `validateLeaderboardEntry` CF re-grades it. Composite index: `entries` on `scoreKey DESC, durationMs ASC`. Rules + CF + index **DEPLOYED to prod 2026-10-15**. Swipeable tabs (`PageView`, per-board cache). Phase 2 (nightly `aggregateLeaderboards` CF + snapshot reads + stale-streak expiry) and full server re-grade are not built. Design: `docs/features/daily-challenge-leaderboard.md`. Doc: `docs/features/daily-challenge.md`. Tests: `test/services/daily_challenge_test.dart`, `test/services/drill_range_lookup_test.dart`, `test/services/coach_level_resolver_test.dart`, `test/services/coach_persona_test.dart`, `test/services/challenge_sound_service_test.dart`, `test/services/leaderboard_service_test.dart`.

### 18b. Engagement Notifications (feature-flagged: `engagement_notifications`, Phase 1)
Duolingo-model retention pushes for the Daily Challenge. Phase 1 = the **device-scheduled streak-saver**: completing a challenge schedules tomorrow's reminder at 19:00 local (`StreakSaverService.defaultReminderHour`; Phase 2 replaces this with a per-user computed hour) via `flutter_local_notifications` `zonedSchedule` — true local time, works offline. Copy is **coach-voiced** (`notification_copy.dart`, pure: 2–3 variants per type×coach, variant rotated by challenge number; `re_engage` is ALWAYS neutral/no-shame). Every push writes a **`notification_events`** doc (`notification_events_service.dart`: logScheduled → markCancelled | markOpened/markPlayed with the Duolingo **2-hour reward** `convertedWithin2h`) + PostHog mirror (`notif_scheduled/opened/converted`) — this is the admin pipeline AND the future bandit's reward table. Pending-event handoff is by exact doc id via SharedPreferences (no query, no index). Prefs (`notification_prefs_service.dart`, `users/{uid}.notif` map): master + per-category (streak/leaderboard/reengage) + quiet hours (22–08 default, streak-saver exempt) + `tzOffsetMinutes` refreshed on load; Settings screen section (flag-gated, English-only); muting streak also cancels any queued reminder. Guards in `streak_saver_service.dart`: flag, prefs, `debugDayOffset != 0` (admin runs touch nothing), streak ≥ 1. Tap routing: payload `engagement:{type}:{eventId}` → open-stamp + push DailyChallengeScreen (promo-paywall pattern incl. cold start). Admin dashboard: **Notifications tab** in final-table-web (`api/notification-events.js` Admin-SDK reader + `NotificationsTab`) — sent/open/convert cards, by-type/coach pies, per-user sentAt→openedAt→playedAt timeline. Rules for `notification_events` (owner create/update own, uid/type/sentAt immutable) + `notification_stats` **deployed 2026-10-16**. **Phase 2 send-time (built/deployed 2026-10-16)**: `cron-send-times.js` (web repo, nightly) writes `users/{uid}.notif.activeHourUtc` from each user's PostHog modal active hour (ONE grouped HogQL query, `distinct_id`+`toHour`; needs a PostHog **personal** key `phx_` in `POSTHOG_PERSONAL_KEY`+`POSTHOG_PROJECT_ID` — falls back to `lastActiveAt` hour until then). Hourly `scheduleEngagement` CF matches the user's LOCAL hour via `tzOffsetMinutes` (pure math in `send_time_logic.dart`, mirrored in TS), applies guardrails + ~10% holdout, fires streak-risk / re-engage via `user_notifications` + `notification_events` (`source: 'server'`). FCM tap (`main.dart` `_handleNotificationNavigation` `daily_challenge` action) stamps the open + routes to the challenge. Pushes show the **coach mascot** as the icon/image: device path via `CoachIconService.largeIconPath` (copies `assets/mascots/{coach}_happy.png` to cache → `FilePathAndroidBitmap` large icon); server path via `imageUrl` on the `user_notifications` doc (hosted `finaltable.io/email/coach-*.png`) → `sendPushNotification` sets `android.notification.imageUrl` + `apns.fcmOptions.imageUrl` (iOS image needs a Notification Service Extension — text-only until added). Coach id is mirrored to `users/{uid}.notif.coachId` on pick so the server scheduler can voice/icon the push. Reward reconcile is folded into `validateLeaderboardEntry` (a new leaderboard entry = played → stamps the most recent unconverted event's `convertedWithin2h`). Indexes: `notification_events(uid,sentAt desc)` + `(uid,dayKey,source)`. Research: `docs/features/engagement-notifications-research.md`; plan: `engagement-notifications-plan.md`. Tests: `test/services/notification_copy_test.dart`, `notification_prefs_test.dart`, `streak_saver_test.dart`.

### 18c. Authored Game-Tree Challenge (on `main` 2026-10-21, behind the admin-only `daily_challenge` flag)
Replaces the RNG preflop drill on selected Daily Challenge days with a **real solver game tree**: the hero plays a fixed hand (e.g. 99 as LJ vs BTN 3-bet, flop T♠9♣4♦) street by street, may pick ANY legal action at each hero node, is graded against the solver's exact per-hand action frequency, and the villain responds deterministically from the data — so the hand branches on the hero's choices and the decision count varies with the line taken. Layers (all pure below the service; no Flutter in models/walker/grader):
- `lib/models/authored_tree.dart` — `AuthoredTree`/`TreeNode` (Firestore-serializable; nodes keyed by id, `rootId`, `heroHandClass`, per-node `actions` + sizing + per-action frequency grids). `lib/models/authored_spot.dart` — `AuthoredAction` (fold/check/call/raise/allin, `.wire` strings), `AuthoredDecision`; also holds the earlier scripted-line template model (`lib/data/authored_spots_data.dart` is the embedded first-generation LJ-vs-BTN data — **not wired into any screen**; the tree path supersedes it)
- `lib/services/authored_tree_walker.dart` — drives the tree: hero `applyHeroAction` → grade → auto-`advanceVillains` by the villain's most-likely action until the next hero node or a terminal. An action with NO solved continuation (synthetic options, un-walked side-lines like the 4-bet) is still graded honestly, then the hand **reroutes** along the solver's dominant branch (`lastReroute`) so every run reaches a real terminal; FOLD always ends the hand
- `lib/services/authored_spot_grader.dart` — frequency-only bands (export carries no EV): ≥0.65 correct / ≥0.15 ok / <0.15 mistake; emits the same `DrillGradeResult` as the RNG grader so verdicts, streaks, coach voice, share and leaderboard work unchanged
- `lib/services/authored_tree_service.dart` — loads `authored_spots/{id}` from Firestore (4s timeout) with a bundled fallback `assets/authored/{id}.json`. **Day schedule** `loadDay(dayKey)`: Firestore `authored_days/{yyyy-MM-dd}` = `{hands: [≤5 tree ids]}` (written by `tool/gto_export/schedule_day.js`) → bundled `assets/authored/days.json` (its old testing `default` was replaced by a deterministic rotation) → null = RNG day. The schedule is read with `Source.server`; offline/timeout blocks play with a Retry card (prevents offline answer peeking)
- **Scoring** (`lib/services/daily_scoring.dart`, mirrored 1:1 by `dailyAccuracy()` in `validateLeaderboardEntry` — keep in sync): decision BEST 1 / GOOD 0.5 / LEAK 0; **hand accuracy = pot-weighted mean** (weight = pot BB at the decision, floored at 1); **day score = mean of hand accuracies, 0..100%** (each hand counts the same, whatever its line length); `scoreKey` = accuracy ×10; perfect = every decision BEST. Stored as verdict letters grouped by hand with `|` (`ccoc|cc|…`, RNG days `c|c|o|c|m`; no `|` = one hand) + a flat `weights` list aligned with the letters
- `AuthoredDayRunner` (in `authored_challenge_screen.dart`) plays the day's hands back to back in one route ("Hand 2/5"); closing mid-day records nothing
- **Coach commentary** (`lib/services/authored_situation.dart`, pure): before every decision the coach talks CASUALLY in the persona's voice (Duke/Prof. Vega/Nova phrase pools) — reacts to the villain's move, reads each new board card + what the hero now holds (`HandReader`: set/overpair/top pair/draws/…, plus "pairs the board / three diamonds / fills straights" warnings), then hands the decision back. It never names the right action and never recaps the hero's own move. Deterministic per spot+coach (shared voice-clip cache). Also `stacks()` (live hero/villain stacks from the history), `facingLabel()`/`actionLabel()` (results rows: "BTN 3-bet to 7.3BB → you call 7.3BB")
- **UI rules**: action buttons are design-system `AppButton` pills (Fold secondary · Check/Call white · Bet/Raise primary · All-in destructive) with the amount on the `subLabel` second line (added to `AppButton`, scales down instead of wrapping); coach mascot overflows the top of both the pre-decision bubble and the feedback card; seats sit just outside the neon rail (`_seatRing`, rail ≈ 64%×82% of the painted oval); board cards shrink to fit the felt on turn/river; amounts always read `BB`; real suited cards ("9♠ 9♥") in coach text and results — the VOICE says the class ("pocket nines")
- **Results**: day accuracy %, verdict dots grouped by hand, one collapsible section per hand (header: hand #, mini card faces, "LJ vs BTN", dots, hand accuracy); rows = street + board card faces, then "what you faced → what you did · coach: …"
- `lib/screens/training/authored_challenge_screen.dart` — the runner (table widget, villain chips, feedback phase, coach bubble, `authored_range_grid.dart` 5-action range view). `daily_challenge_screen.dart` tries the day schedule first and falls back to `DrillTableScreen`; results show the day accuracy % plus a per-hand breakdown; the coach sets up each spot before the decision (`authored_situation.dart`, also computes live stacks)
- Authoring is out of band: `tool/gto_export/build_tree.js` (Node) reads a solver full-tree Google Sheet export → tree JSON → `authored_spots/{id}` via Admin SDK (`service-account.json`, `node_modules/`, `*.local.json` are gitignored). `bet` is normalized to `raise`; a missing child = terminal leaf. Firestore rules: `authored_spots` + `authored_days` clients read, `allow write: if false`; `leaderboard_daily` verdicts = `^[com|]+$`, ≤60 chars, optional `weights` list ≤50 (**rules edited, NOT yet deployed**)
- Tests: `test/services/authored_spot_test.dart`, `authored_tree_walker_test.dart`, `authored_tree_real_data_test.dart` (loads the real bundled JSON: 66 nodes, full hero lines preflop→terminal), `authored_situation_test.dart`, `daily_scoring_test.dart`, `authored_day_schedule_test.dart`
- ⚠️ `validateLeaderboardEntry` CF now uses the accuracy formula — **built, NOT deployed**. Deploy it TOGETHER with the rules (`firebase deploy --only functions:validateLeaderboardEntry` + `firestore:rules`); the old deployed CF would rewrite new entries' scores to the old 0..5 sum. NOTE (2026-10-26): the authored-day Firestore rules (`authored_days`/`authored_spots` read) ARE deployed live — verified.
- **Fixes 2026-10-26** (on-device play of authored days): (1) **Unreachable-node grading** — the solver only lists hands that can reach a node; on a deep reroute line the hero hand may be absent, which used to misgrade the player's move as freq=0 LEAK with a contradictory coach line. `AuthoredTreeWalker.advanceVillains()` now ENDS the hand at a hero node where the hero hand has no frequency (`TreeNode.hasHeroFreq`) — unreachable nodes are never presented. (2) **Coach text** (`authored_spot_grader.dart`/`authored_situation.dart`/`coach_persona.dart`): "You've flopped X" only fires for a genuine MADE hand that connected with the board (overpairs say "You have an overpair"; overcards/draws/underpairs suppressed, via `HandRead.made`/`.overpair`); **bet vs raise** verb now from `toCallBB > 0` (opening = bet, over a bet = raise; preflop opens stay raise) in `_label`/`_noun`; the persona `{action}` substitution uses a street-aware `DrillGradeResult.recommendedWord`; and an OK verdict where the hero picked the solver's TOP action now AFFIRMS it ("A valid play — most frequent choice, a close mix") instead of implying a better line. (3) **Position normalization** — solver sheets title `UTG1`/`UTG2`; the app uses `UTG+1`/`UTG+2`. `_normalizePos()` in `authored_challenge_screen.dart` maps aliases (UTG1→UTG+1, MP→LJ, MP2→HJ, EP→UTG, …) for hero+villain so the villain seat is found (was rendering the real villain as folded); `build_tree.js` also normalizes its output positions. Tests: new walker unreachable-node test; coach/grader/situation suites. 931 tests pass.

### 18d. Daily Challenge Replays + hard-paywall value-prop (on `main` 2026-10-25, bumped 2.1.5+20)
- **Replays** — replay a PAST day's challenge for **unranked** practice, tier-gated (free=none, Pro=last 15 days, Elite/Club=unlimited, back to the epoch 2026-10-14). Decision 2026-10-22. Entry: a "Past challenges" button on the DC intro → a month calendar grid (`daily_challenge_calendar_screen.dart`); tap a past day → `daily_replay_screen.dart`. The spots reproduce exactly (`configFor`/`seedFor`/`loadDay` are pure functions of the date). **Replays NEVER write to the ranked store/streak/leaderboard** — both a product choice and a correctness requirement (streaks are derived from saved ranked results via `computeStreaks`, so back-dating would corrupt them). Results persist to a SEPARATE store `DailyReplayStore` (SharedPreferences `daily_replay_results`) so the calendar remembers them across restarts; **latest replay wins**. Gating = `lib/services/daily_replay_limits.dart` (pure; `replayWindowDays`/`earliestReplayDay`/`isReplayable`/`isLockedByTier`), reactive on `premiumStatusStream`. Calendar nav arrows hide (not grey) at the month boundary. Results reuse the extracted shared `lib/widgets/daily_result_breakdown.dart` (the collapsible per-hand, card-faces view, factored out of the DC screen). `DailyChallengeResult.build(...)` is a shared result-assembly factory used by both the normal play path and replay. **Pure client-side — no Firestore, no rules, no deploy.** Tests: `daily_replay_limits_test.dart` (16), `daily_replay_store_test.dart` (4, incl. the ranked-store separation guarantee).
- **Hard-paywall value-proposition screen** (`lib/screens/value_proposition_screen.dart`) — "How Does the Free Trial Work?" explainer shown after a plan is picked, before the purchase; trial length + price read from the STORE product (never hardcoded); staggered fade-in; CTA opens the real store sheet via `_startPurchase`. Hard-gate race fix in `hard_paywall_gate.dart` (re-reads the first-run flag reactively instead of once at mount). Plan cards gained a DC-replay feature line (Pro = 15 days, Elite = unlimited).
- **Onboarding** — username is ALWAYS asked now (`UsernameService.hasCompletedUsernameSetup()` no longer treats a null doc / missing `hasSetUsername` flag as "done"; "done" requires a real `username` OR the flag true — new users are always asked, legacy users with usernames are spared, read-errors stay lenient). After the onboarding demo spot the authored runner's last-hand button says "Done" (`lastHandLabel` param) and a NEW final step `daily_challenge_info_step.dart` ("Your daily poker workout": 5 spots/day, experience-tuned, coaches explain lines) runs before Home + the in-app tour.
- **Leaderboard username** — `_submitToLeaderboard` opens `UsernameSetupScreen(leaderboardContext: true)`: an info note + skippable button; skip submits with the display-name fallback (`Player####` last resort); once skipped it stops re-prompting.
- All copy localized across 11 locales. 930 tests pass, analyzer clean, gen-l10n 0 untranslated.

### 18e. Daily Challenge AI coach feedback (on `main` 2026-10-28, behind `daily_challenge`)
Persona-driven coach feedback for the authored game-tree days, **pre-generated in batch** (NOT per decision — the app only grades locally + reads one cached Firestore doc; zero LLM calls at play time). Three coaches (Duke/`grinder`, Prof. Vega/`professor`, Nova/`nova`; repo source `coaches/{duke,vega,nova}.json`, display ids map to the stored keys). Lines are grounded ONLY in the solver frequencies + the authored **fact block** (sheet column M = JSON: `hero_hand`, `hand_class`, `solver`, `facts`, `villain_view`, `threats`, `wrong_action_notes`, `key_concept`, `concept_tags`, `level_hints{beginner/intermediate/advanced}`; column N = `mags_note` override). Out-of-band pipeline (`tool/gto_export/`): `build_tree.js` (parses col M → `authored_spots`, **deals the exact `hero_hand` combo**) → `generate_feedback.mjs` (Anthropic **Message Batches** API, prompt-cached system per coach; validates the fact block with 6 content checks and REJECTS the day on any failure; one request per **spot × node × action × coach × level** → 2 variants; number/never_say/opening validation → retry once → `key_concept` fallback; writes `daily_challenge_lines/{dayKey}`; warms voice via the `coachSpeech` CF). **Storage shape: `hands[spotKey][nodeId][action][coachId][level]` — `nodeId` is MANDATORY** (a repeated action across streets would otherwise overwrite; a preflop call once showed flop two-pair text). The generator ABORTS on a key collision. Client: `DailyCoachLinesService.lineForAction({spotKey, nodeId, coachKey, action, level, uid, …})` navigates the nested shape + a deterministic per-user-per-day variant pick (`FNV-1a hash(uid|dayKey|spotKey|nodeId|action|level) % 2`); the authored screen passes the current tree node id + the player's `CoachLevel` (`CoachLevelResolver`). Villain's response is hidden through the feedback card and fades/scales in on "Next" (times with the setup line). A **cost estimate + confirmation** gates every full run (`--yes` skips; `--dry`/`--sample` don't trigger it) — a 5-spot 100BB day ≈ $3-4; regenerate ONLY the changed day, `--dry` first. ⚠️ ElevenLabs quota exhausted (resets ~2026-11-13) → voice silent, coach types. Contract: `tool/gto_export/FEEDBACK-SCHEMA.md`; ops guide: `README-feedback.md`; diary `2026-10-28-daily-challenge-ai-coach-feedback.md`. Tests: `test/services/daily_coach_lines_test.dart`, `authored_situation_test.dart` (BB-defense group).

### 18f. Notification send time, admin push, paid nudges (2.1.8+24, 2026-11-05)
- **Send time:** `activeHourUtc` is the user's best hour to convert, written nightly by `cron-send-times` in final-table-web (`_send_time_score.js`: plays weigh 3, hand/session 2, opens 1; opens within 30 min of a push ignored; avoids quiet hours; source `scored`, `default` = 20:00 local, or `lastActiveAt`). `POSTHOG_PERSONAL_KEY` + `POSTHOG_PROJECT_ID` are optional and add PostHog signals + timezone backfill. Server and device both send 1 hour before it. The fixed morning window is gone.
- **Server decisions:** `functions/src/engagement_policy.ts` (pure, tested). Comeback pushes only on lapsed days 2/5/14. One push per user per day across device + server; admin campaigns do not count. No streak push 00:00-07:59 local (the device moves its reminder to 21:00). Users without an `fcm_tokens` doc get no event.
- **Admin push:** "Send push" tab, `api/admin-push.js` + `_push_campaign.js` in final-table-web. No app update needed, but tap actions are limited to what released apps handle (`daily_challenge`, `open_app`). Mass send is super-admin only. `promotional` reaches only `notif.offers == true`. No tier filter (server tier mirror is empty).
- **Paid nudges (flag `paid_nudges`, admin-only):** `paid_nudge_service.dart`, `paid_nudge_logic.dart`, `spot_quiz_logic.dart`: `trial_recap`, `missed_day`, `paywall_return`, `spot_quiz` (action buttons, past spots 1-3 days old, unranked). Device-scheduled because only the client knows the true tier. Need `notif.offers` (consent: Settings, one-time sheet after a challenge or on the hard paywall). Caps: 2 offers per rolling 7 days, one push per day, none if inactive 14+ days, never today.

### 18g. Range Read (flag `range_read`, default OFF; authored game-tree days + replays)
After a hero decision's verdict + coach feedback is revealed, about once per HAND the coach asks a range question about the action the player PICKED: "Which of these hands would ALSO / NOT <action> here?" with 3 hand-class options (1 right, 2 wrong, shuffled). The tap shows right/wrong, each option's solver frequency, a persona reaction, then Next. Not related to the `spot_quiz` notification feature.
- Pure logic `lib/services/range_read_logic.dart` (+ persona phrases `range_read_phrases.dart`, English-only): pool = union of the node's freq keys minus the hero class minus hands with 0 live combos (board + hero cards as blockers); correct/wrong by freq of the picked action (>= 0.65 in, <= 0.10 out; mixed hands never offered; need 1 + 2). Question type/options are hash-picked (`stableHash`), deterministic per `dayKey|treeId|nodeId` (same for all users on the same line). `plan()` picks the 1st or 2nd ELIGIBLE decision (`stableHash(dayKey|treeId) % 2`), or the hand's last one if it ends first; max one per hand; never when the hand already has >= 10 letters.
- Scoring encoding (no server/rules/CF change): the answer is ONE extra verdict letter right after its decision (`c` right, `m` wrong), weighted with that decision's pot. `DailyChallengeResult.build(quizzes:)` merges letters/weights and adds a summary row (`DailySpotSummary.rangeRead`, JSON `k:'rr'`); old stored JSON (no kind) still parses. A wrong answer breaks "perfect".
- Caps: `tool/gto_export/build_tree.js` `MAX_HERO_DECISIONS_PER_HAND` is now 9 (5 x (9+1) = 50 weights, 54 chars); `schedule_day.js` counts +1 per hand. Old 10-decision trees are protected by the client >= 10-letters guard.
- UI in `authored_challenge_screen.dart` (`_rangeReadPanel`); Next/Show range hidden until answered. `rangeRead` param on `AuthoredChallengeScreen`/`AuthoredDayRunner` (default true; the onboarding demo passes false). Results: `lib/widgets/range_read_result_row.dart` (shared by DC results + replay breakdown). Chrome localized in 11 locales (`rangeRead*` keys). Tests: `test/services/range_read_logic_test.dart`.

---

## Data Structures

### Hand Data Format
```dart
{
  'handNumber': int,
  'buttonPosition': int,
  'playerCount': int,
  'actions': List<Map<String, dynamic>>,
  'startTime': String (ISO 8601),
  'endTime': String (ISO 8601),
  'boardCards': {
    'flop': List<String>,  // ['A♠', 'K♥', 'Q♦']
    'turn': String?,       // '2♣'
    'river': String?       // '9♠'
  },
  'ourHoleCards': { 'card1': String, 'card2': String },
  'showdownData': { 'seat1': {'card1': String, 'card2': String}, ... },
  'reachedShowdown': bool,
  'potAmount': double,
  'preflopPot': double?, 'flopPot': double?, 'turnPot': double?, 'riverPot': double?,
  'winnerId': int,
  'heroPositionName': String,  // 'BTN', 'CO', 'MP', etc.
  'heroSeatNumber': int,
  'playerNames': { '1': String, '2': String, ... },  // seat → name
  'playerIds': { '1': String, ... },                  // seat → userId (for dealer mode)
  'smallBlind': double, 'bigBlind': double,
  'gameType': String,  // 'cash' or 'tournament'
  'isChoppedPot': bool?, 'choppedWinners': List<int>?,
  'individualShares': Map<int, double>?, 'sharePerWinner': double?,
  'isStarred': bool?, 'tags': List<String>?, 'notes': String?,
  'isScouted': bool?  // preflop-only scouting record (hero folded, opponents logged)
  'bbSeat': int?,           // real BB seat (dead button / dead SB aware); absent on hands saved before 2026-11-06
  'sbSeat': int?,           // real SB seat; ABSENT when the small blind was dead (nobody posted)
  'smallBlindDead': bool?   // true only on a dead small blind. Readers: no bbSeat = old hand, use labels/button fallbacks
}
```

### Action Data Format
```dart
{
  'player': int,              // Seat number (1-9)
  'action': String,           // 'fold', 'check', 'call', 'bet', 'raise', 'all-in'
  'street': String,           // 'preflop', 'flop', 'turn', 'river'
  'timestamp': String,        // ISO 8601
  'buttonPosition': int,
  'playerName': String?,
  'playerId': String?,        // userId or opponentId
  'isCurrentUser': bool,
  'playerPosition': String?,  // 'BTN', 'CO', etc. — calculated once at hand start
  'playerStack': double?,     // CRITICAL: Stack size at time of action
  'amount': double?           // Amount for bet/raise/call
}
```

**Action Amount Rules:**
- **Preflop raises**: Store TOTAL amount (e.g., raise to 1500)
- **Postflop raises**: Store ADDITIONAL amount (e.g., raise 20000 on top)
- **Calls**: Store actual amount player put in (handles all-in for less)
- **All-in**: Treated as equivalent to bet/raise for stats detection

### User Stats Format (`user_stats/{userId}`)
```dart
{
  'userId': String,
  'totalHands': int,        // ALL hands dealt (denominator for VPIP/PFR)
  'handsPlayed': int,       // VPIP hands only
  'walksCount': int,        // Everyone folded to BB
  'wonHands': int,
  'vpipCount': int, 'pfrCount': int,
  'threeBetCount': int, 'threeBetOpportunity': int,
  'fold3betCount': int, 'facing3BetCount': int,
  'cbetCount': int, 'cbetOpportunity': int,
  'stealCount': int, 'stealOpportunity': int,
  'checkRaiseFlopCount': int, 'checkRaiseFlopOpportunity': int,
  'totalSessions': int, 'totalPlayTimeMinutes': int,
  'positionHandsPlayed': Map, 'positionVpipCount': Map,
  'positionPfrCount': Map, 'positionThreeBetCount': Map,
  'lastUpdated': Timestamp
}
```

---

## Critical Statistics Logic

### VPIP/PFR Denominator
```dart
eligibleHands = totalHands - walksCount
vpip% = (vpipCount / eligibleHands) * 100
pfr% = (pfrCount / eligibleHands) * 100
```
- **NEVER** use `handsPlayed` as denominator (gives ~100%)
- Walk hands excluded because BB had no opportunity to act

### 3-Bet Detection (`StatsCalculator.didPlayerThreeBet`)
A 3-bet is the **2nd voluntary raise** preflop. Blinds are forced bets, NOT an
open — they do NOT count as raises. Counting voluntary raises only:
- 1st voluntary raise = the open ("2-bet"; a limp/call before it is not an open)
- 2nd voluntary raise = **3-bet**
- 3rd voluntary raise = 4-bet, etc.
```dart
int raiseCount = 0;
for action in preflop_actions:
  if isRaiseAction(action):   // excludes blinds; includes all-in
    raiseCount++;
    if raiseCount == 2 && action.player == hero:
      return true;  // THIS is a 3-bet (the re-raise over the open)
```
- All-in counts as a raise for detection purposes
- `hadThreeBetOpportunity`: exactly 1 voluntary raise (the open) already happened when the player acts. Does NOT count 4-bet opportunities (2+ prior raises).
- `facedThreeBet`: player opened (1st voluntary raise), then the 2nd voluntary raise (a 3-bet) happened by someone else
- `didFoldTo3Bet`: facing a 3-bet and folded

### Stats Update Flow
```
saveHand() called
  ├─ Save to Firestore + local SQLite
  ├─ _updateUserStatsFromHand() → UserStatsService.updateStatsAtomic()
  │   └─ Runs ALL 7 StatsCalculator detection methods
  │   └─ Builds delta map, atomic Firestore transaction
  ├─ _updateOpponentStatsFromHand() → OpponentStatsService.updateStatsAtomic()
  │   └─ Only for saved opponents with created profiles
  └─ Session totalHands++
```

**CRITICAL**: Stats must be updated in ONE place only. Previously had double-counting bug where both `FirebaseService._updateUserStatsFromHand()` and `PokerSessionManager._updateOptimizedStats()` updated stats.

---

## Key Services

### Core Services
| Service | File | Purpose |
|---------|------|---------|
| FirebaseService | `lib/services/firebase_service.dart` (1631 lines) | Session/hand CRUD, stats orchestration |
| LocalStorageService | `lib/services/local_storage_service.dart` | SQLite mirror of Firebase (schema v22; v20 = completeness/statsApplied/flagMeta, v21 = bbSeat/sbSeat/smallBlindDead, v22 = sessions.sessionType, idempotent ADD COLUMN) |
| UserStatsService | `lib/services/user_stats_service.dart` | Atomic user stat transactions |
| OpponentStatsService | `lib/services/opponent_stats_service.dart` | Atomic opponent stat transactions |
| StatsCalculator | `lib/services/stats_calculator.dart` | Pure stat detection functions (testable) |
| PlayStyleDetector | `lib/services/play_style_detector.dart` | Player classification |
| BankrollService | `lib/services/bankroll_service.dart` | Bankroll goals + stats aggregation |
| AuthService | `lib/services/auth_service.dart` | Firebase Auth wrapper. Forgot-password uses Firebase's built-in reset email; the branded reset page is NOT in this repo — it lives in the separate `final-table-web` repo (finaltable.io/reset_password, deployed via Vercel) |

### Club/Dealer Services
| Service | File | Purpose |
|---------|------|---------|
| ClubService | `lib/services/club_service.dart` | Club CRUD, membership, roles |
| EventService | `lib/services/event_service.dart` | Event lifecycle, rankings |
| DealerService | `lib/services/dealer_service.dart` | Dealer sessions, hand management |
| SeatService | `lib/services/seat_service.dart` | QR-based seat assignments |
| TableService | `lib/services/table_service.dart` | Table management |
| ClubNotificationService | `lib/services/club_notification_service.dart` | Club notifications |
| WaitlistService | `lib/services/waitlist_service.dart` | Cash game waitlist |

### Voice/Real-time Services
| Service | File | Purpose |
|---------|------|---------|
| CloudSpeechService | `lib/services/cloud_speech_service.dart` | Voice recognition (2.5s segments → Deepgram) |
| SonioxService | `lib/services/soniox_service.dart` | Direct Soniox WebSocket with poker context |
| WebSocketService | `lib/services/websocket_service.dart` | Socket.IO real-time sync |
| ActionParser | `lib/services/action_parser.dart` | Parse speech transcripts to poker actions |

### Other Services
| Service | File | Purpose |
|---------|------|---------|
| SubscriptionService | `lib/services/subscription_service.dart` | Subscription orchestration (see Subscription section for the 3-layer split with `revenuecat_client.dart` + `subscription_logic.dart`) |
| FCMService | `lib/services/fcm_service.dart` | Push notifications (fire-and-forget!) |
| DeepLinkService | `lib/services/deep_link_service.dart` | Email invitation deep links |
| AiAnalyzerService | `lib/services/ai_analyzer_service.dart` | Hand analysis API calls |
| FeatureFlagService | `lib/services/feature_flag_service.dart` | Global remote feature flags (Firestore `app_config/feature_flags`, super-admin toggles on Profile, offline cache). Gated: training_drills, ai_hand_analysis, leak_detector, daily_challenge, engagement_notifications, hard_paywall, easy_hand_logging, live_insights, paid_nudges, single_hand, range_read. Re-subscribes to `app_config` on sign-in |
| AnalyticsService | `lib/services/analytics_service.dart` | PostHog product analytics (EU cloud). distinct_id = Firebase uid (matches RevenueCat customer_id — the warehouse join key); identity auto-follows authStateChanges. Event vocabulary lives in the service header — fire each event at ONE canonical site only. All calls fire-and-forget/no-throw; no-op without `POSTHOG_API_KEY` (tests, dev) |
| PartnerGrantService | `lib/services/partner_grant_service.dart` | Admin-granted free tiers with expiry (see Subscription section) |
| SkipHandScoutingService | `lib/services/skip_hand_scouting_service.dart` | On/off toggle for live scouting mode |
| RangeGridService | `lib/services/range_grid_service.dart` | Hero hand range-grid index (local+cloud dedupe) |
| ActivityHeartbeatService | `lib/services/activity_heartbeat_service.dart` | DAU heartbeat: `users/{uid}.lastActiveAt`, 1h throttle, fire-and-forget |
| Leak Detector services | `lib/services/leak_extractor.dart`, `leak_engine.dart`, `leak_report_service.dart` | Frequency leak coaching (see Key Feature 15) |
| LedGridPublisher | `lib/services/led_grid_publisher.dart` | Experimental ESP32 LED range board payload + push (see Key Feature 17) |
| StatsVerificationService | `lib/services/stats_verification_service.dart` | Debug audit: recompute stats from raw hands, print report |
| Drill services | `lib/services/drill_*.dart` | Training drills: engine, grader, GTO charts, Nash push-fold |
| Authored tree services | `lib/services/authored_tree_service.dart`, `authored_tree_walker.dart`, `authored_spot_grader.dart` | Solver game-tree Daily Challenge: load (Firestore + asset fallback), walk, frequency grading (see Key Feature 18c) |

### Social Feed Services (see Key Feature 14)
| Service | File | Purpose |
|---------|------|---------|
| FeedSanitizer | `lib/services/feed_sanitizer.dart` | Pure sanitization (identity/card stripping) — privacy-critical, unit-tested |
| FeedPublisher | `lib/services/feed_publisher.dart` | Best-effort dual-write of sanitized, delay-stamped feed docs |
| FeedService | `lib/services/feed_service.dart` | Follower-side reads: live sessions, recaps, rail data |
| FollowService | `lib/services/follow_service.dart` | Follow graph, blocks, FCM `live_{uid}` topic subscriptions |

---

## Key Models

| Model | File | Purpose |
|-------|------|---------|
| HandRecord, ActionRecord, PokerSessionManager | `lib/models/hand_state_machine.dart` | Hand/session state machine |
| PokerGameState, PlayerState | `lib/models/poker_game_state.dart` | Game state, player tracking |
| GameType, PlayerAction, BettingRound | `lib/models/game_types.dart` | Core enums |
| UserStats | `lib/models/user_stats.dart` | 7 metrics + position breakdowns |
| OpponentStats | `lib/models/opponent_stats.dart` | Same structure for opponents |
| Opponent, PlayerType | `lib/models/opponent.dart` | Opponent profile + classification |
| ClubEvent | `lib/models/club_event.dart` | Event data model |
| EventRanking | `lib/models/event_ranking.dart` | Live ranking data |

---

## Navigation

### Bottom Navigation Bar (`lib/widgets/global_bottom_nav_bar.dart`)
- **Home** → HomeScreen
- **Opponents** → MyOpponentsScreen
- **+FAB** (center) → LoggingModeSelectionScreen
- **Sessions** → SessionHistoryScreen
- **Profile** → ProfileScreen

### Key Screens
| Screen | File | Notes |
|--------|------|-------|
| Home | `lib/screens/home_screen.dart` | Bankroll, activity, events, club links |
| Hand Logging | `lib/screens/poker_hand_screen.dart` | Main gameplay interface |
| Hand Details | `lib/screens/hand_actions_screen.dart` | Review hand with AI analysis |
| Statistics | `lib/screens/statistics_screen.dart` | Overview only (tabs removed) |
| Session History | `lib/screens/session_history_screen.dart` | Cash/Tournament tabs |
| Opponents | `lib/screens/my_opponents_screen.dart` | Opponent list with stats |
| Profile | `lib/screens/profile_screen.dart` | User profile, bankroll |
| Seat Setup | `lib/screens/seat_setup_screen.dart` | Table config with visual layout |
| Logging Mode | `lib/screens/logging_mode_selection_screen.dart` | Full vs quick logging |
| Session Setup | `lib/screens/unified_session_setup_screen.dart` | Unified full/quick session setup |
| Paywall | `lib/screens/paywall_screen.dart` | 3 paid tiers, `preselectedTier` param |
| Admin | `lib/screens/admin/` | Partner grants, club requests, support requests (super-admin only) |
| Earnings Chart | `lib/screens/earnings_chart_screen.dart` | Landscape zoom/pan chart |
| Dealer Table | `lib/screens/dealer/dealer_table_screen.dart` | Dealer voice + manual logging |
| Club Dashboard | `lib/screens/club/club_dashboard_screen.dart` | Club overview, events |
| Event Dashboard | `lib/screens/club/event_dashboard_screen.dart` | Live rankings |

### Navigation Patterns
- Push/pop with MaterialPageRoute
- Named route `/player_session` for PlayerSessionScreen
- Deep links: `pkr://` scheme for club/event/seat invitations
- PopScope on poker_hand_screen prevents accidental back navigation

---

## Firebase Structure

```
users/{userId}/
  uid, displayName, displayNameLower, email, createdAt, updatedAt,
  lastActiveAt?,   — DAU heartbeat (ActivityHeartbeatService), server timestamp, ≤1/hour
  subscriptionTier?, subscriptionTierExpiresAt?   — mirrored by revenuecatWebhook CF; rules gate paid features on these

user_stats/{userId}/
  totalHands, handsPlayed, walksCount, vpipCount, pfrCount,
  threeBetCount, threeBetOpportunity, fold3betCount, facing3BetCount,
  cbetCount, cbetOpportunity, stealCount, stealOpportunity,
  checkRaiseFlopCount, checkRaiseFlopOpportunity,
  wonHands, totalSessions, totalPlayTimeMinutes,
  positionHandsPlayed, positionVpipCount, positionPfrCount, positionThreeBetCount

poker_sessions/{sessionId}/
  userId, sessionName, smallBlind, bigBlind, hasBBante, playerCount,
  ourSeatNumber, gameType, startTime, endTime, totalHands, handsLogged,
  biggestPot, biggestPotBB, isIndividualSession, buyInAmount, totalBuyIn,
  startingStack, currentStack, stackHistory, participantIds, isLive,
  isDealerSession, finishedPlace?, fieldSize?, prizeWon?
  poker_hands/{handId}/
    handNumber, buttonPosition, actions[], boardCards, ourHoleCards,
    showdownData, potAmount, winnerId, playerNames, playerIds,
    isChoppedPot, choppedWinners, tags, notes, isStarred

opponents/{opponentId}/
  name, notes, createdAt, lastSeenAt, color, userId

opponent_stats/{opponentId}/
  (same structure as user_stats)

clubs/{clubId}/
  name, ownerId, settings, address, phone, description
  members/{memberId}/ - role, joinDate
  tables/{tableId}/ - status, dealerId, qrCodes
  events/{eventId}/ - status, tableIds, startTime, gameType, isPublic
    final_standings/results - ranked player list
  notifications/{notificationId}/

session_results/{resultId}/
  userId, userEmail, amount (net profit), gameType ('cash'|'tournament'),
  timestamp, createdAt, buyInAmount?, prizeWon?, finishedPlace?, fieldSize?,
  durationMinutes?

dealers/{userId}/
  accountType: 'player'|'dealer'|'admin', clubIds[]

dealer_sessions/{sessionId}/
  players, status, blinds, eventId
  hands/{handId}/ - actions, board, winner

seat_assignments/{id}/
  clubId, tableId, seatNumber, playerId, playerName, status, chipStack

user_notifications/{notificationId}/
  (club notifications for specific users)

partner_grants/{grantId}/
  userId, tier, status ('active'|'expired'|'revoked'), expiresAt (Timestamp)

follows/{followerId}_{followedId}/ — follow edge + denormalized display names
blocks/{blockerId}_{blockedId}/    — existence denies future follow creates in rules

feed_sessions/{sessionId}/    — sanitized session presence + stackHistory copy (social feed)
feed_hands/{...}/             — sanitized hand copies, visibleAt-stamped
feed_stack/{...}/             — sanitized stack entries, visibleAt-stamped

app_admins/{userId}/          — super-admin allowlist
club_requests/{requestId}/    — club registration requests (admin approves)
support_requests/{requestId}/ — in-app support requests
app_config/                   — feature_flags, promotions (super-admin toggles)
authored_spots/{spotId}/      — solver game trees for the Daily Challenge; written only via tool/gto_export (Admin SDK), clients read (rules not yet deployed)
```

---

## Game Settings

### BB Ante
- **Immutable**: Set at session creation, cannot be changed mid-session
- Stored as `hasBBante: bool` in session document
- BB ante amount included in player's `betThisRound` for pot calculations

### Blinds
- SB and BB always set together
- Stored as `double` throughout — supports decimal values for small-stakes cash games (e.g. $0.25/$0.50)
- Cash game input allows decimals; tournament input restricted to whole numbers
- All money/chip inputs accept comma OR dot as decimal separator via `DecimalInputFormatter` + `parseDecimal()` (`lib/utils/decimal_input.dart`) — see UI Bugs pattern 5
- Display uses `formatBlindValue()` helper (in `poker_game_state.dart`) — shows `0.25` not `0.25000`
- Can increase during tournament (level changes)
- On preflop: BET is always invalid, RAISE is always valid

### Button Position
- Locked during active hand (cannot be moved)
- Rotates each hand automatically via ONE pure function, `lib/utils/blind_rotation.dart` (TDA Rule 34, cash + tournament, no setting): BB = next live seat after last BB; SB = last BB seat; BTN = last SB seat. Memory = last hand's BB/SB SEAT numbers, kept after the seat empties
- **Dead button** (last SB seat empty) and **dead small blind** (last BB seat empty, nobody posts, no dead money) are real: `PokerGameState.buttonDead` / `smallBlindDead`, `deadSeats`. `effectiveSBPosition` is the EMPTY seat on a dead SB (check `smallBlindDead` before treating it as a poster). Heads-up: BTN = SB, nobody pays BB twice
- Advance exactly once per hand (`rotateBlindsForNextHand`: startNewHand, Skip, fold tick). `initializePot` / `recalculateActionOrder` re-derive from the memory and never advance it. Setting `buttonPosition` from outside is a MANUAL move = new baseline (memory restarts from it)
- Position names in dead hands come from `getPositionNameForActivePlayers(..., deadSeats:)` (empty seats are ring slots: nobody is BTN on a dead button, nobody SB on a dead SB). See POKER_SEATING_RULES.md

### Empty Seats
- Table supports up to 9 seats, some may be unoccupied
- Blinds and action order skip empty/inactive seats; an empty seat can still hold the button or the SB (dead button / dead SB)
- Player count uses active players, NOT total seats

---

## Known Bug Patterns & Prevention

### Stats Bugs (Most Common)
1. **Double-counting**: Stats must be updated in ONE place only (FirebaseService)
2. **Wrong denominator**: Use `totalHands - walksCount` for VPIP/PFR, NOT `handsPlayed`
3. **3-bet = 2nd voluntary raise**: Count voluntary raises preflop: open=1st, 3-bet=2nd, 4-bet=3rd. Blinds are forced (not an open) and don't count.
4. **All-in ignored**: Always use `isRaiseAction()`/`isBetAction()` helpers that include 'all-in'. Also include 'all-in' in per-action switch statements.
5. **Dealer mode zero stats**: Must pass `playerIds` map and update ALL players' stats
6. **Opponent VPIP per-action**: VPIP must be per-hand (0 or 1), preflop only. Use boolean flags, not per-action increment.
7. **Walk BB missing**: In walk hands, BB has no actions recorded. Use `findBigBlindSeat()` from blind posts to identify BB for walk counting.

### Hand Logging Bugs
1. **Pot not initialized**: Must call `initializePot()` after `startNewHand()` in ALL code paths
2. **River no winner dialog**: Handle river betting completion case explicitly
3. **Preflop gesture**: Use `gameState.isValidAction()` not `hasBetThisRound` for raise detection
4. **Hole cards lost**: Show hole cards dialog BEFORE hand completion, not after
5. **Hand ID collision**: Always use timestamp suffix in hand document IDs
6. **Short-stack clamp crash**: `double.clamp(min, max)` throws when min > max — any bet/raise amount clamp must first check whether the player's stack is below the minimum and resolve it as all-in for less (Crashlytics 90a88414; see `test/short_stack_bet_clamp_test.dart`)

### Position Bugs
1. **UTG wrong seat**: Use active player count, NOT total seats (9)
2. **Position after skip**: Skip button must call `sessionManager.startHand()` to recalculate
3. **Calculate once**: Store position name in action records at hand start, never recalculate

### Session Bugs
1. **Field name mismatch**: Ensure save and read use same field names (totalHands vs handsLogged)
2. **Final stack lost**: Call `addFinalStackEntry()` before `endSession()`
3. **Duplicate sessions**: Only ONE code path should create poker_sessions records
4. **Non-player sessions**: Check `participantIds` before updating stats for live sessions
5. **Missing buyInAmount**: Individual sessions must save BOTH `buyInAmount` AND `totalBuyIn` — analytics reads `buyInAmount` for display, `totalBuyIn` for calculations

### UI Bugs
1. **FAB hit testing**: Stack clipBehavior is visual only — add GestureDetector within Row bounds
2. **Controller disposal crash**: Move `setState()` to `.then()` callback after dialog closes
3. **Cache staleness**: Static caches must be invalidated when data changes
4. **Gradient harshness**: Apply 0.6 opacity to ALL gradient colors, use elliptical shape
5. **Comma decimal separator**: EVERY money/chip/blind text input must use `DecimalInputFormatter` and be parsed with `parseDecimal()` (`lib/utils/decimal_input.dart`) — never `FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))` (silently deletes the comma: RO user typing "50,00" got BB 5000) and never bare `double.tryParse` on user-typed text

### Firestore Rules Bugs
1. **Admin-on-behalf-of-user writes**: flows the super admin performs FOR another user (club-request approval writes the new owner's `dealers/{uid}` doc and updates a club whose `ownerId` is the requester) need explicit `isSuperAdmin()` allowances in `firestore.rules` — owner-only rules deny them (production bug 2026-08-02, fixed + deployed). When adding admin flows, trace EVERY write against the rules.
2. Rules changes must be deployed (`firebase deploy --only firestore:rules`) — editing the file does nothing live. Smoke-test club flows after any rules scoping change (ROADMAP item 3).

### Tournament Math Bugs
1. **Never compare chip amounts across blind levels**: blinds grow ~100x in an MTT. Biggest-pot uses BB-relative comparison; best/worst hand uses pot-to-stack ratio. Any new "biggest/best X" tournament stat must normalize by BB level or stack.

### Auth/Network Bugs
1. **Auto-logout**: Firebase authStateChanges emits null on network issues → add 3s recovery delay
2. **FCM blocking**: ALL FCM operations must be fire-and-forget with 5s timeouts using `unawaited()`
3. **Blind posting stale**: Always post blinds with CURRENT player list, not previous hand's

### Environment Bugs
1. **Firestore slow writes**: Flutter 3.41.x has Firestore write performance regression → use 3.38.10
2. **iOS simulator mismatch**: Flutter 3.38 requires iOS 18.5 runtime, not iOS 26
3. **Dependency version cascade**: Upgrading Flutter requires upgrading ALL Firebase/plugin deps together
4. **Debug keystore mismatch**: Different keystore = INSTALL_FAILED_UPDATE_INCOMPATIBLE → uninstall app first
5. **iOS push needs `aps-environment`**: `Runner.entitlements` = `development` (Debug), `RunnerRelease.entitlements` = `production` (Release + Profile). Without it iOS gets no APNs/FCM token, silently.

---

## Testing

### Test Files (`test/`)
Tests are organized in subdirectories mirroring `lib/`:
- `test/services/stats_calculator_test.dart` — 950+ lines, 95+ test cases for all 7 metrics
- `test/models/user_stats_test.dart` — percentage calculations and edge cases
- `test/all_in_test.dart` + `test/all_in_edge_cases_test.dart` — All-in logic
- `test/side_pot_calculator_test.dart` — Side pot calculations
- `test/services/pokerstars_export_test.dart`, `test/services/csv_export_service_test.dart` — Export
- `test/services/drill_training_test.dart`, `test/services/drill_gto_charts_test.dart` — Training drills
- `test/utils/user_facing_error_test.dart` — Error message mapping
- `test/fixtures/mock_hand_actions.dart` — Shared test fixtures
- `test/multi_pot_dialog_selection_test.dart` — Dialog selection logic
- `test/HAND_LOGGING_SPEC.md` — hand-logging behaviour spec (bug diagnoses live here, not in code comments)
- Hand-logging regression suite: `hand_logging_edge_cases_test.dart`, `raise_gesture_mode_test.dart`, `seating_boundary_test.dart`, `shown_cards_test.dart`, `table_change_discard_test.dart`, `side_pot_display_test.dart`
- `test/onboarding_state_test.dart` — tour state machine
- `test/services/subscription_logic_test.dart` + `test/services/subscription_service_test.dart` — tier resolution, purchase overrides, service flow against `FakeRevenueCatClient`
- `test/services/feed_sanitizer_test.dart` — social feed privacy guarantees (identity/card stripping) — treat failures here as privacy leaks, not glitches
- `test/services/leak_detector_test.dart`, `test/services/flop_strength_test.dart` — leak detector extraction/bands
- `test/services/daily_challenge_test.dart` — Daily Challenge shared-puzzle determinism, verdict/score mapping, streak math
- `test/services/authored_spot_test.dart`, `authored_tree_walker_test.dart`, `authored_tree_real_data_test.dart` — authored game-tree grading bands, walker/reroute logic, real exported tree (reads `assets/authored/*.json` from disk)
- `test/services/activity_heartbeat_test.dart`, `test/services/led_grid_publisher_test.dart`, `test/short_stack_bet_clamp_test.dart`

### Testing Checklist
- [ ] Test with both cash and tournament games
- [ ] Test with different player counts (2-9 players)
- [ ] Test with empty seats (e.g., 6-handed at 9-max)
- [ ] Verify stats update correctly after each hand
- [ ] Check VPIP/PFR/3-bet calculations use correct denominators
- [ ] Verify play style detection with 50+ hands
- [ ] Test with BB ante enabled and disabled
- [ ] Test blind level changes in tournaments
- [ ] Verify local storage fallback when offline
- [ ] Test all-in with side pots and chopped pots
- [ ] Test dealer mode stats track for all players
- [ ] Verify navigation confirmation on active session

---

## Code Style Guidelines

### Naming Conventions
- Classes: PascalCase (`HandStateManager`)
- Files: snake_case (`hand_state_machine.dart`)
- Variables: camelCase (`heroSeatNumber`)
- Constants: camelCase or SCREAMING_SNAKE_CASE

### Debug Logging
- Use `LoggerService.log(LogLevel.DEBUG, tag, message)` — never `print()` in new code
- Comment out debug logs before committing: `// print('Debug message')`
- Never commit active print statements

### Design System Usage
- **Unification in progress** — see `lib/design_system/README.md` for the phase plan and rules; run `python3 tool/design_lint.py` before committing UI work (hardcoded-value count must not increase; `--fix` auto-replaces exact token matches)
- Always use `AppColors`, `AppTypography`, `AppSpacing`, `AppDecorations` constants
- Use design system components (GlassyCard, PrimaryButton, etc.) over custom containers
- New screens must use Modern Dark theme (AppTheme), not legacy PokerFriendTheme

---

## Open Items / Known Limitations
- ⚠️ **Authored game-tree challenge (18c)**: `firestore.rules` (`authored_spots`/`authored_days` read + leaderboard verdict shape) and the `validateLeaderboardEntry` accuracy CF are NOT deployed (deploy together, by name); only ONE tree exists so far (5 hands/day needs 4 more exports + `schedule_day.js`); ElevenLabs free quota was exhausted 2026-10-21 (resets 2026-11-13) — coach voice silent until the plan is upgraded
- ⚠️ **Club rules hardening (audit B5, commit 725c067) committed but NOT yet deployed** — run `firebase deploy --only firestore:rules` together with a club smoke test (invitation, approval, role flows)
- ⚠️ **Social feed lag disabled for testing**: the STASHED `FeedPublisher.lag = Duration.zero` — restore `Duration(hours: 1)` when the feed stash is popped, before ANY release with feed code (see Key Feature 14)
- Social feed tier-mirror backfill for existing subscribers not run (rules deny paid users until their next RevenueCat event)
- Position mismatch between hand card and details view (needs investigation)
- Deep link app-not-installed handling not implemented
- Hand logging screen not yet migrated to new design system (plan exists)
- Voice speaker enrollment blocked (Soniox WebSocket doesn't support speaker ID)
- No real-time sync between user devices
- Play style detection requires 50+ hands
- Session analytics endpoint not deployed on backend
- Flutter 3.41.x Firestore regression — monitor releases before upgrading
- Google Sign-In: old debug keystore SHA-1 needs registering in Firebase Console

---

**Last Updated**: November 12, 2026
**Maintained by**: User + Claude
**Update this file**: After major feature additions, architectural changes, or new bug patterns

<!-- gitfri-design-system -->
## Design system

This project follows the design system in `design-system/DESIGN.md` (rules, styles, components), with the styles as W3C design tokens in `design-system/tokens.json`. Read it before changing any UI: use its styles and components by name, and don't invent new colours, sizes or fonts. Through the gitfri MCP, `get_design_system` returns the same.
<!-- /gitfri-design-system -->
