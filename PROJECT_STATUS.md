# Patra — Project Status & Issue Audit

_Audit date: 2026-10-18 · Branch: `main` @ `00f1b06`_

> ⚠️ **This file describes open security holes.** The GitHub repo is public. Rotate the leaked secrets (section 3.1) and lock down Firestore **before** committing or sharing this file.

---

## 0. Fix progress (branch `fix/security-and-core-loop`)

Checks run: `flutter analyze` (0 errors), `flutter test` (9 tests passing), `flutter build web --release` (builds; the old Cloudinary secret and API key are not in the bundle).

### ✅ Done in code
- **Firestore rules rewritten** (`firestore.rules`):
  - access is limited by owner or match membership;
  - a verified `@thapar.edu` email is required;
  - a match can only be created when both people have liked each other;
  - only the receiver can mark a message read;
  - reports are write-only;
  - everything not listed is denied.
- **The secret is out of the client.** The Cloudinary secret and key were removed from `config_service.dart` and the dead `cloudinary_config.dart`. 591 `android/app/build` artifacts are untracked and now gitignored.
- **Auth:**
  - `AuthGate` is the app root and routes: login → verify email → resume profile setup → app.
  - Only `@thapar.edu` emails can sign up or log in. Ownership is verified with a **6-digit code (OTP) emailed to the college address** (Cloud Functions `sendEmailOtp` / `verifyEmailOtp` in `functions/`). Codes expire after 10 minutes, with 1 email per minute and 5 per hour, 5 wrong attempts allowed, and codes stored hashed. On success the account is marked verified, which the rules require.
  - The account is created at step 1 and the profile at the end. An interrupted signup resumes on the next login, so accounts can't get orphaned.
  - There is one case-insensitive `@thapar.edu` check, and `thapr.edu` is gone.
  - The fake OTP and password-reset screens were deleted; Firebase's reset-link flow is used instead.
  - The login error no longer reveals which emails have accounts.
- **Privacy:**
  - Email and date of birth moved to `users/{uid}/private/details`. Existing profiles migrate themselves on the next app open.
  - Age is recomputed, so it no longer goes stale.
  - Shared snapshots (likes, matches, notifications) contain only name, photo, age and bio.
  - Story location is opt-in and rounded to about 100 m. There are no fake campus coordinates and no "Lat/Lng" text.
- **Matching:**
  - Deterministic match IDs, created in a transaction together with the like and both notifications, so there are no duplicates or race conditions.
  - A super-like is a request, not an instant match.
  - "Like Back" means liking back, and "Dismiss" records a pass, so requests clear properly.
  - Legacy duplicate matches are collapsed.
  - The matches list listens live to both sides of each match.
- **Safety:** unmatch, block (hides both people everywhere and ends the match) and report (with reasons) are in the chat menu. Account deletion with a password check is in Settings.
- **Feed:** `DiscoveryService` pages through completed profiles and excludes yourself, anyone you swiped on, matched with, or blocked: about 7 queries instead of all users plus 3 reads per card. The ML dependency and the "AI Pick" badge are removed, the down-swipe that recorded nothing is disabled, and the next page loads when the deck ends.
- **Chat:**
  - The message and `lastMessage` are written in one batch.
  - Messages that arrive while the thread is open are marked read.
  - Time headers work.
  - Typing writes are throttled.
  - The fake image, voice and call buttons and "Active now" are gone.
  - The composer is disabled once a match ends.
  - The queries that scanned every match in the database were removed.
- **Notifications:** the match animation handler lives inside the signed-in app, cancels its subscription, queues notifications and fires once per match.
- **Crashes and UX:**
  - photo reorder no longer crashes, photos can be removed, and uploads are compressed;
  - the DOB picker allows exactly 18+;
  - signup steps keep their input, and Android back goes to the previous step;
  - the password dialog can no longer close signup, and the Finish button no longer hangs or double-submits;
  - iOS camera and photo permission strings are added, and background location is removed;
  - QR sharing no longer crashes without photos, and QR likes become normal requests;
  - missing photos no longer crash avatars;
  - the map refreshes markers, isn't blank when empty, and the location pin no longer duplicates;
  - the story viewer resumes after a pause, records views, and can't double-close;
  - profile edit Cancel reverts, and the gender and "looking for" options match signup;
  - story and profile photo upload works on web;
  - the test write and test button, the mock data with real student emails, and the client-side story mass-delete are removed.
- **ML server:** the `/api/debug/firebase` endpoint, which leaked user documents, is removed. Debug mode is off by default, and the server listens on localhost only.
- **Deleted 21 dead, duplicate or dangerous files**, including `data_import_util.dart`, the backups, the fake scanner, and duplicate profile, camera and composer files.

### ⚠️ Needs a person (not done by code)
1. **Rotate secrets now:**
   - Cloudinary API secret;
   - Firebase service-account key;
   - JWT, session, cookie and encryption secrets;
   - anything else in the old `api_keys.env`.
2. **Purge git history.** Run `git filter-repo --invert-paths --path android/app/build --path build/web/assets`, then force-push. This rewrites history for everyone, so coordinate with the team first.
3. **Set up and deploy the OTP functions.** This needs the Firebase Blaze plan and an SMTP email provider; see `functions/README.md`. Until they're deployed, new users can't get past the verify screen.
4. **Test, then deploy the rules.** Run the Firestore emulator (needs Java) to exercise `firestore.rules`, then `firebase deploy --only firestore:rules`.
5. **Run the data migration.** Use `scripts/migrate_privacy.py` with the *new* service account: dry run first, then `--apply`.
6. **Firestore console:** add a TTL policy on `stories.expiresAt`.
7. **Cloudinary console:** restrict the `patra_dating_app` unsigned preset (formats, max size, fixed folder).
8. **Firebase console:** enable email enumeration protection and App Check.
9. **Tell existing users** that they must verify their `@thapar.edu` email once. (Accounts on any other domain, e.g. created through the old `thapr.edu` typo allowance, are blocked; there should be none.)

### ⏳ Still open
- **Server-side jobs** (Cloud Functions): delete Cloudinary images for expired or deleted stories and for deleted accounts; clean up other users' likes that reference a deleted account; handle the report review queue.
- **Gender-preference filtering** in the feed. There is no "interested in" field yet, because "looking for" holds intents like Friends or Long Term.
- **Push notifications (FCM)**, image caching (`cached_network_image`) and chat pagination.
- **Story camera:** lifecycle bugs (disposed controller after the gallery opens, front/back camera on resume, "Retake" going back to Profile). The editor's stickers and text colour are still discarded.
- **Design pass:** a theme and brand system, consistent buttons with semantics, and removing the Discover tab's fake bottom bar and map-mode sheet.
- **ML backend (Phase 3):** API authentication, the empty-result bug, field mismatches and deployment.
- Replace `print` with a logger, and decide on the remaining unused files: `personality.dart`, `story_carousel_viewer.dart`, `swipe_analytics_*`, `snapchat_map.dart`, `web_fallback_map.dart`, `match_notification_badge.dart`, `ml_service.dart`.

---

## 1. What Patra is

Patra (also branded "PremPatra" on some screens) is a dating/connection app for college students. It is currently scoped to **Thapar University**: signup only accepts `@thapar.edu` emails, and the map is centred on the Thapar campus.

The core loop:

1. Sign up with a college email, then go through an 8-step onboarding: email/password, username, gender, date of birth, "looking for", hobbies, photos, bio/location.
2. **Home**: Tinder-style swipe deck. Right = like, left = dislike, up = super-like.
3. A mutual like creates a **match**, shows a match animation, and opens a **chat**.
4. **Discover**: a "Snap Map" style campus map of 24-hour **stories** that users post with their location.
5. **Profile**: Instagram-style profile with photos, bio and interests, an editor, a story camera, QR profile sharing, and settings.
6. A separate **Python ML backend** (`ml-backend/`) is meant to rank the swipe feed.

### Tech stack

| Layer | What's used |
|---|---|
| App | Flutter (Dart SDK ^3.6), Material, `flutter_card_swiper`, `flutter_map` (OSM/ArcGIS tiles), `camera`, `image_picker`, `geolocator`, `qr_flutter`, `lottie` |
| Auth | Firebase Auth (email/password) |
| Database | Cloud Firestore, accessed directly from the client. No Cloud Functions. |
| Media | Cloudinary unsigned upload preset. Firebase Storage is configured in `storage.rules` but never used. |
| ML | Python Flask API (`ml-backend/api_server.py`) using firebase-admin, pandas, sentence-transformers (unused) |
| Hosting | Flutter web build on Vercel. The ML backend is **not deployed anywhere**. |
| Push notifications | None. There is no FCM; notifications are in-app only. |

### Size & health snapshot

- ~29k lines of Dart in ~108 files under `lib/`, plus ~2.5k lines of Python.
- `flutter analyze`: **0 errors**, 7 warnings, ~650 infos. These include 329 `print`s, 188 deprecated APIs, and 42 `use_build_context_synchronously` (a `BuildContext` used after `await`, which can crash).
- **27 of 108 Dart files are dead code**: nothing reachable from `main.dart` imports them (list in section 6).
- Tests: the only test is the default Flutter "counter" template, which tests nothing in this app.
- 591 Android build artifacts are committed to git. Some contain secrets (see section 3.1).

---

## 2. Feature status

Legend: ✅ works · 🟡 partial / buggy · 🎭 fake (UI only, no real logic) · ❌ missing

| Area | Feature | Status | Notes |
|---|---|---|---|
| **Auth** | Email/password signup | 🟡 | Works, but the account is only created at the **last** step, and errors (email in use, username taken) only show up there. |
| | College email restriction | 🟡 | A client-side `endsWith('@thapar.edu')` check. Email verification is sent but **never enforced**, so anyone can type any `@thapar.edu` address. |
| | Login | 🟡 | Works, but doesn't check `emailVerified` or `isProfileComplete`. The field says "Email or username", but only email works. |
| | Session persistence | ❌ | `main.dart` always opens `LoginPage`. `AuthWrapper`/`AuthStateManager` exist but are unused. |
| | Forgot / reset password | 🎭 | Accepts **any 6-digit code** and then shows "Password reset successful" without changing anything. Details in section 3.2. |
| | Logout | ✅ | |
| | Delete account | ❌ | `AuthService.deleteAccount` exists but nothing calls it, and it would leave all other user data behind. |
| **Onboarding** | 8-step flow | 🟡 | "Skip" on step 1 enters the app **without an account**. Going back loses input. Photo reorder crashes. |
| | Personality quiz | 🎭 | `personality.dart` can't be reached, and its answers are never saved. |
| **Discovery** | Swipe deck | 🟡 | Loads **every user** with no filtering by gender, orientation or age. Already-matched users reappear. Nothing happens when the cards run out. |
| | ML-ranked feed | 🎭 | The backend URL is `localhost` (debug) or a placeholder (release), and the backend always returns `[]` because of a bug. The feed always falls back to "all users", but still shows an "AI Pick" badge. |
| **Matching** | Like → mutual match | 🟡 | Works, but there are race conditions, duplicate matches, and three incompatible match schemas. Details in section 4.2. |
| | Super-like | 🟡 | **Creates a match instantly without the other person's consent.** |
| | Requests tab (incoming likes) | 🟡 | Accept creates a duplicate match and the request never clears. "Dismiss" does nothing on the backend. |
| | Match animation | 🟡 | Only fires if the app was opened with an existing session, which never happens (see Session persistence). |
| | Unmatch / block / report | ❌ | None exist. This is a must-have for a dating app. |
| **Chat** | Text messaging (real-time) | ✅ / 🟡 | Real-time listener works. Swipe-created matches show "Unknown User". There's no pagination, and time headers are broken. |
| | Typing indicator | 🟡 | Works, but writes to Firestore on every keystroke and cursor move. |
| | Read receipts | 🟡 | `isRead` is written but never shown. It's only updated when the thread is opened. |
| | Image / voice messages | 🎭 | The buttons send fake "Shared an image" / "Voice message (0:32)" text messages. |
| | Video / voice call | 🎭 | "Coming soon" buttons. |
| **Stories** | Camera + gallery → edit → post | 🟡 | Works on mobile. **Broken on web**, which is the Vercel deployment. Stickers and text colour are discarded on upload. |
| | 24h expiry | 🟡 | Enforced only by client-side filtering. Documents and images are never really deleted. |
| | Viewing others' stories | 🟡 | Only reachable through map markers. The view is never recorded. Auto-advance stops after a pause. |
| **Map** | Story map | 🟡 | Shows the **exact GPS** of each story. Markers freeze after the first load. The tab is blank when there are no stories. |
| **Profile** | View / edit | 🟡 | Edited age is never saved. The primary photo goes stale. Cancel doesn't revert. Photos can't be removed. |
| | QR share | 🟡 | Showing your QR works. **Scanning is disabled on all platforms**, so QR likes go nowhere. |
| **Settings** | Toggles: notifications / location / dark mode | 🎭 | Local booleans that are never saved or used. |
| | Privacy / Security / Help / Edit Profile | 🎭 | No-ops or TODOs. |
| **Analytics** | Swipe analytics page | 🎭 | Can't be reached, and it reads collections no one writes. |
| **Notifications** | Push | ❌ | No FCM. |

---

## 3. 🚨 Critical issues (P0): fix before any real users

### 3.1 Secrets are committed to the public GitHub repo

- `android/app/build/intermediates/compressed_assets/debug/out/assets/flutter_assets/api_keys.env.jar` and `.env.jar` are **tracked in git**. They contain real-looking values for:
  - the **Cloudinary API key + API secret**;
  - **JWT / refresh / session / cookie / encryption secrets and salt**;
  - **Firebase service-account fields** (private key ID, client email). The private-key field looks truncated, but treat the account as compromised.
  - all Firebase API keys.
- `build/web/assets/api_keys.env` and `.env` were committed in `e098db9` and removed in `34291f8`. They are **still in git history**, and were probably served publicly by Vercel at the time.
- The **Cloudinary API secret is hardcoded** as a `String.fromEnvironment` default in `lib/services/config_service.dart:116-119`, so it is compiled into the public web JS bundle. Anyone with the key and secret can list or delete every user photo through Cloudinary's Admin API.

**Fix:**
1. **Rotate** the Cloudinary secret, the Firebase service-account key and the JWT/session secrets.
2. `git rm -r --cached android/app/build` and add `**/build/` to `.gitignore`.
3. Purge history with `git filter-repo`.
4. Remove the secret defaults from `config_service.dart`. **The client should never hold an API secret.**

### 3.2 The database is wide open

`firestore.rules` (the rules in force) is:

```
match /{document=**} { allow read, write: if true; }
```

**Anyone on the internet**, not just app users, can use the public web API key to:
- read every user's email, date of birth, location and photos;
- read, write or delete any chat between any two people;
- edit anyone's profile, create fake matches, or delete all stories and users.

`firestore_production.rules` exists but **cannot be deployed as-is**:
- It checks `resource.data.users`, but match documents use `user1Id`/`user2Id`.
- It covers a top-level `/messages` collection, but the app uses `matches/{id}/messages`.
- It has no rules for `likes`, `super_likes`, `dislikes`, `like_requests`, `match_notifications`, `stories`, `typing_indicators`, `swipes` or `user_analytics`. All of those would be denied.
- Signup's username-uniqueness query runs **before** login, so it would be blocked.

**Fix:** Write real rules for each collection:
- users can only write their own document, and only allowed fields;
- other users get read access to a **public profile subset** only;
- only match members can read or write a chat;
- likes can only be created with `fromUserId == request.auth.uid`.

Add Firebase **App Check**.

### 3.3 Exact student locations are public (safety risk)

- Story locations are stored with full GPS precision (`story_edit_page.dart:198-203` → `story_service.dart:39-41`), together with `userId`, `username`, `userPhoto` and `timestamp`.
- Every client streams the **whole** `stories` collection, including expired stories. With the open rules, anyone can build a named student's location history.
- Coordinates are also shown as text ("Lat: 30.3541, Lng: 76.3637") to every viewer.
- Stories without a location get **fake Thapar coordinates**.
- Android declares `ACCESS_BACKGROUND_LOCATION`, and iOS declares the "Always" location keys, even though only foreground location is used. This is a Play/App Store policy risk.

**Fix:**
- Round or fuzz coordinates (for example to ~100–500 m), or snap them to named campus zones.
- Make location opt-in per story.
- Limit who can see a story (matches or friends only; never blocked users).
- Remove the background location permissions.

### 3.4 Fake password reset

- `loginPage.dart:204-229` calls Firebase `sendPasswordResetEmail`, which emails a reset **link**. It ignores the result and always moves on.
- `forgotPasswordPage.dart:126` accepts `enteredCode == "123456" || enteredCode.length == 6`, so **any 6 digits pass**.
- `passwordResetPage.dart:161-165` only does `Future.delayed(2s)` and then shows "Password Reset Successful!". **No password is changed.** Users will believe they have a new password, then get locked out.

**Fix:** Delete the code and new-password screens. Show "Check your email for a reset link" and let Firebase's link flow handle the rest.

### 3.5 Unverified college identity and age

- Email verification is never enforced. `isEmailVerified` is written once as `false` and never read or updated. The college-only promise is not real.
- The domain checks are inconsistent:
  - signup UI: `@thapar.edu` only;
  - `auth_method.dart`: also allows `@thapr.edu`, which looks like a typo domain that someone else could register;
  - none of the checks handle case.
- 18+ is enforced only by the client-side date picker. `age` is client-written and editable. The DOB step tells users their birthday "will remain private", but `dateOfBirth` is world-readable.

**Fix:**
- Block app access until `user.emailVerified` is true, and re-check after reload.
- Enforce the domain in rules (`request.auth.token.email.matches('.*@thapar[.]edu$')` and `email_verified == true`).
- Remove `thapr.edu`.
- Store DOB in a private document, and expose only age in the public profile.

### 3.6 Consent and safety gaps in matching

- **Super-like creates a match with no reciprocity** (`like_service.dart:274-275`). Anyone can open a chat with anyone.
- **Chat has no access control.** `sendMessage` trusts the client-supplied `matchId`/`receiverId`, and `deleteMessage` deletes any message by ID.
- **There is no block, report or unmatch anywhere.** For a dating app this is a launch blocker, and the app stores require it for apps with user-generated content.
- **Private data is copied into shared documents.** `MatchesService` copies the user's **email**, interests and location into match docs and `match_notifications`. QR `like_requests` include the email.

### 3.7 Dangerous or test code in the client

- `lib/utils/data_import_util.dart` creates Firebase Auth users with the password `TestPass123!`. `deleteAllTestUsers()` deletes **every** document in `users`. It is unused, but it should be deleted.
- `lib/services/requests_service.dart` contains hardcoded real UIDs and **real student email addresses** in mock data (lines ~108-116, 244-245), plus a fake "Emma" profile. Remove these.
- `loginPage.dart:240` writes a `test/connection` document to Firestore **on every rebuild** of the login page.
- `StoryService.initializeAutoCleanup()` runs before login on every client, so any device can bulk-delete stories.

---

## 4. Backend issues (Firestore logic + ML service)

### 4.1 Auth & profile data

| # | Issue | Where |
|---|---|---|
| B1 | **Account is created at the end of onboarding.** If `createUser` succeeds but the Firestore `set` fails, the user is **locked out for good**: signup says "email in use" and login says "profile not found". | `auth_method.dart:122-155` |
| B2 | `isProfileComplete` is written but never read, so there is no "resume onboarding" for half-created profiles. It is set to `true` even when every photo upload failed. | `cloudinary_service.dart:518` |
| B3 | **Username uniqueness is check-then-write** with no transaction or reservation document, so two signups can take the same name. | `auth_method.dart:112-119` |
| B4 | `age` is computed once at signup and never refreshed. Edited age in the profile editor is never saved. | `cloudinary_service.dart:531`, `profile.dart:1389-1396` |
| B5 | `updateUserProfile` writes `photoUrls` but not `photoUrl`, and several screens read `photoUrl` first, so the primary photo goes stale. | `auth_method.dart:319` |
| B6 | Two "updated" fields are used: `lastUpdatedAt` vs `updatedAt`. Three auth services write different schemas. | `auth_method.dart`, `auth_service.dart`, `cloudinary_service.dart` |
| B7 | Password rules differ by layer (8 chars with mixed case in the UI vs ≥6 in the service). Error messages reveal whether an email is registered. The email is printed to the log on every login. | `auth_method.dart:26,102` |
| B8 | Photo uploads run one at a time, failures are silently dropped, and there is no size or quality limit on picked images. | `cloudinary_service.dart:44-108` |

### 4.2 Discovery, likes & matches

| # | Issue | Where |
|---|---|---|
| M1 | **There are three match writers with three different schemas.** `LikeService` writes `user1Data.username/photoUrl`. `MatchesService` writes `name/photo/email`. `CloudinaryService` writes `users[]` (dead code, but it's the shape the production rules expect). The chat UI reads `name/photo`, so **every swipe-created match shows "Unknown User"**. | `like_service.dart`, `matches_service.dart`, `cloudinary_service.dart:457-471`, `chat.dart:425-483` |
| M2 | **Duplicate matches.** Match IDs are auto-generated and nothing runs in a transaction. Duplicates come from: two simultaneous likes; swiping after a pending request; accepting a request (which deletes from the wrong collection, `like_requests` instead of `likes`, so it can be accepted again); and super-likes that skip the existing-match check. | `like_service.dart:62-136`, `matches_service.dart:77-85` |
| M3 | **Non-atomic writes**: like → match → notifications, and message → `lastMessage`. Use a batch or transaction. | `like_service.dart`, `chat_service.dart:48-58` |
| M4 | **The feed loads the entire `users` collection** with no filtering by gender, orientation, age or completed profile, and no pagination. Then it does **3 reads per candidate** to check for prior swipes. | `cloudinary_service.dart:352-395`, `homePage.dart:148-152` |
| M5 | The "already swiped" filter reads a `swipes` collection that the client **never writes** (`saveSwipeAction` is never called). Matched users are not excluded. A down-swipe records nothing, so the person reappears. | `cloudinary_service.dart:419` |
| M6 | `Match.fromFirestore` hard-casts `matchedAt as Timestamp`. That value is `null` in the local pending snapshot after `serverTimestamp()`, which can crash or blank the list. Same for `MatchNotification.createdAt`. | `match.dart:32`, `match_notification.dart:31` |
| M7 | The matches list only listens live to `user1Id == me`. The `user2Id` side is a one-time `.get()`, so the user who accepted may not see the new match. | `matches_service.dart:108-144` |
| M8 | `MatchNotificationHandler` wraps only `LoginPage`, subscribes once (with no user at a cold start), is disposed by `pushReplacement` after login, and never cancels its subscription. As a result, **match notifications effectively never show**. | `main.dart:69`, `match_notification_handler.dart` |
| M9 | Requests "Dismiss" does nothing on the backend. QR likes go to `like_requests`, which no screen displays. Super-likes never appear as requests. | `chat.dart:154-157`, `qr_share_service.dart` |
| M10 | `getTotalUnreadMessageCount` and `getRecentChats` listen to **every match in the database** and download all messages (both currently unused, but they must not ship). | `chat_service.dart:142-284` |
| M11 | Leaked listeners: `chat.dart` adds new stream listeners on **every tab switch**. The `discovery.dart` and `profile.dart` story streams are never cancelled. | `chat.dart:33-45,93`, `discovery.dart:43`, `profile.dart:148` |
| M12 | Daily swipe limits (100, or 10 super-likes) are defined but never enforced. | `swipe_analytics_service.dart:155` |
| M13 | No composite indexes for the `swipes`/`interactions` queries, so those analytics queries fail. | `firestore.indexes.json` |

### 4.3 Stories & media

| # | Issue | Where |
|---|---|---|
| S1 | Expiry uses the **client clock** (`expiresAt = DateTime.now() + 24h`) and only client-side filtering. No TTL policy, no Cloud Function. Cloudinary images are **never deleted**, not even on manual delete. | `story_service.dart:57-60,159-209` |
| S2 | **Stories are uploaded twice.** The first upload goes to `profile_images` and its URL is discarded. | `story_edit_page.dart:258-259` |
| S3 | **Story upload and profile-photo upload fail on web** because they use `dart:io File`. The web-safe `uploadImageFromXFile` exists but isn't used. | `story_edit_page.dart:253-256`, `story_service.dart:86`, `profile.dart:1137,1316,1376` |
| S4 | `viewedBy` is world-readable (it reveals who viewed whom). `isViewed` is a single global flag, not per viewer. | `story_service.dart:149-152` |
| S5 | The unsigned Cloudinary preset and hardcoded cloud name let anyone upload anything to the account (abuse and cost risk). | `cloudinary_service.dart:12-16` |
| S6 | On mobile, the `.env`/`api_keys.env` files are not in pubspec assets, so `ConfigService` returns `''` for everything. Only the hardcoded constants keep uploads working. | `config_service.dart`, `pubspec.yaml` |

### 4.4 ML backend (`ml-backend/`)

| # | Issue | Where |
|---|---|---|
| ML1 | **It always returns an empty list.** A duplicate `final_score` column makes `float(row.get(...))` raise. The error is swallowed, the API returns `200 []`, and Flutter falls back silently. Reproduced. | `production/main.py:68,136,171-177` |
| ML2 | **It is not ML today.** It's a hand-weighted score (age 0.3, location string 0.2, interest Jaccard 0.3, gender 0.2). The ELO step sets everyone to 1500. Bio embeddings are imported but never used, yet still load several GB of torch at startup. | `data_match_firebase.py:42-110`, `main.py:120-141` |
| ML3 | **Not deployed.** Flutter points to `http://localhost:5000` (debug) or `https://your-ml-api-url.com` (release). There is no Dockerfile or Procfile. `start_server.bat` runs a file that doesn't exist. | `lib/services/ml_service.dart:7-9` |
| ML4 | **No authentication on any endpoint.** Anyone can fetch any user's recommendations, POST spoofed interactions that change ELO through admin credentials, or call `/api/debug/firebase`, which returns full user docs including emails. CORS is fully open. Debug mode runs on `0.0.0.0` (Werkzeug debugger). | `api_server.py:36,85,175,256,317-324` |
| ML5 | **It won't install or start from a fresh checkout.** `pyyaml>=6.1` doesn't exist. The log directory `production/logs/` is missing, so startup raises FileNotFoundError. The config path is relative to the working directory. | `requirements.txt:18`, `production/settings.yaml:28` |
| ML6 | **Its fields don't match what the app writes.** Python reads `ageMin/ageMax/genderPreference`, which are never written, and ignores the app's `orientation`. The swipe schema is `user_id/target_id/action` vs the app's `userId/targetUserId/actionType`. The app sends `dislike`, but the code expects `reject`. | `data_match_firebase.py:147-166`, `elo_update.py:30-34` |
| ML7 | The ELO logic is backwards (liking someone lowers the target's score). Default ELO is 1000, 1200 or 1500 depending on the file. Each interaction writes 4 documents. | `elo_update.py`, `main.py:95-106` |
| ML8 | Scans the full `users` collection 2–3 times per request (`/api/health` included, which the app calls on every feed load). Single-process dev server, no caching. | `firebase_service.py:75-103` |
| ML9 | `MLIntegrationService` (Dart) is unused and every URL it uses is wrong. `config/settings.yaml` is never loaded and contradicts `production/settings.yaml`. | `lib/services/ml_integration_service.dart` |

**Recommendation:** For the current user count, remove the ML dependency from the feed. Run the filtering and ranking in a Firestore query or a Cloud Function. Bring the ML service back later, once it is fixed, authenticated (Firebase ID-token verification), and deployed (Cloud Run).

---

## 5. UI / UX issues

### 5.1 Fake, test or misleading UI that users can see

- A test "science" button and a no-op refresh button in the Messages app bar (`chat.dart:175-215`).
- An "AI Pick" badge on every card, even though ML never works (`homePage.dart:664`).
- The chat header always says "Active now". The "unread" dot means "a message in the last hour", even your own. Your own avatar is the hardcoded letter "Y".
- Image, voice, video and call buttons that are fake or "coming soon".
- Settings toggles that do nothing. Privacy, Security, Help and "Edit Profile" are no-ops.
- The Discover tab has its own fake bottom bar (Explore/Friends/Add Story/Me, all no-ops) hidden **under** the app navbar. The map-mode sheet options do nothing. A "+" shows "coming soon".
- The QR page tells users to scan with a scanner that doesn't exist.
- "Version 1.0.0 / © 2024" is hardcoded in settings.

### 5.2 Broken flows

- **Signup**:
  - "Skip" on step 1, then "Maybe Later", enters the app with no account.
  - Going back loses everything typed on earlier steps (no keep-alive).
  - Android back exits signup with no confirmation.
  - The password-info dialog auto-pops after 3 seconds and can **close the entire signup flow**.
  - The Finish button spins forever on error, and Skip can double-submit.
- **Photo reorder crashes**: `List.filled(6, null)` is fixed-length, and `removeAt`/`insert` on it throws (`photosStepPage.dart:24,218-222`). There is no way to remove a chosen photo.
- **DOB picker** caps at 1 January of (year − 18), so many people who are already 18 can't pick their birthday (`dobStepPage.dart:30`).
- **Swipe deck** shows blank space after the last card (no `onEnd` or empty state).
- **Chat**: time headers never appear after the first message (the date difference is computed with the wrong sign), and there is no loading, empty or pagination state.
- **Requests**: "Match created!" shows before the async result, plus a second snackbar.
- **Story camera**:
  - It is disposed but still rendered after the gallery picker opens ("used after dispose").
  - Resuming always picks the first camera.
  - It null-crashes when there's no camera or permission is denied.
  - "Retake" goes back to Profile, not the camera.
  - **There is no `NSCameraUsageDescription` / photo-library key in `ios/Runner/Info.plist`, so iOS will crash when the camera opens.**
- **Story viewer**: auto-advance stops after any pause. Only the newest story can be reached. A tap anywhere closes it. A long caption overlaps the location row.
- **Map**:
  - Blank Discover tab when there are no stories (the animation never starts).
  - New stories never appear (markers are built only in `initState`).
  - "My location" adds a duplicate pin on each tap.
  - The back button pops the root route.
- **QR**: crashes for users with no photos (`.first` on an empty list).
- **Profile edit**: "Cancel" doesn't revert changes.

### 5.3 Missing states

- Profile and Share pages: infinite spinner if the profile document is missing or fails to load.
- Matches tab shows "No matches yet" while loading.
- Raw exception text is shown to users (`homePage.dart:178`, `story_edit_page.dart:315`, `profile.dart:1349,1427`).
- Photo upload failures are silent. There is no progress shown during account creation or upload.
- `Image.network` / `NetworkImage` calls have no `errorBuilder`. `NetworkImage('')` is used for users without photos. `via.placeholder.com` is hardcoded as the fallback in about 20 places, and that service is unreliable.

### 5.4 Design consistency

- **There is no theme.** `ThemeData(primarySwatch: Colors.grey)`, with ad-hoc hex colours everywhere:
  - pink on signup and login;
  - indigo `ElevatedButton` on the DOB step only;
  - purple on Profile;
  - yellow/black "Snap Map" on Discover.
- `Color(0xFD79A8)` in `profile.dart:782` is missing its alpha byte, so it renders almost transparent.
- Branding is "Patra" (Ginger font) on login but "PremPatra" (StyleScript) on other screens.
- Three different back-button styles. "Skip" means "skip the whole signup" in one place and "skip this step" in others.
- Story editor stickers and text colour are thrown away. Viewers see plain white text in a different position.
- No OSM/ArcGIS map attribution (required by their terms). The map user agent is `com.example.patra_initial`.
- All strings are hardcoded (no localisation). The Thapar coordinates are hardcoded in 5 places.

### 5.5 Layout & performance

- Steps use `minHeight: MediaQuery.size.height` inside an `Expanded`, so every step scrolls slightly. `IntrinsicHeight` sits inside scroll views, and the Gender step nests scroll views.
- The photo grid uses fixed 100px tiles, which wrap on 360dp screens. The request-card name and age `Row` has no `Expanded` (overflows on long names). The profile-modal close button overlaps the image indicators.
- **No image caching** (`cached_network_image` isn't used). Full-resolution uploads with no compression or thumbnails.
- Every keystroke in chat triggers a Firestore write and a `setState`. Every client keeps a live listener on the full `stories` collection.
- **Accessibility**: almost every button is a bare `GestureDetector`, with no semantics, focus or ripple. Text fields have hints and no labels. Errors are shown only by colour and shake. Grey secondary text is low contrast.

---

## 6. Code health

**Dead files** (not reachable from `main.dart`). Delete these or wire them in:

```
lib/config/cloudinary_config.dart          lib/services/auth_service.dart
lib/pages/auth/personality.dart            lib/services/auth_state_manager.dart
lib/pages/auth/signUpPage.dart             lib/services/ml_integration_service.dart
lib/pages/hobbiesPage.dart                 lib/services/storage_service.dart  (0 bytes)
lib/pages/profile_instagram.dart           lib/services/swipe_analytics_service.dart
lib/pages/story_camera_page_fixed.dart     lib/utils/data_import_util.dart   (dangerous)
lib/pages/story_carousel_viewer.dart       lib/utils/email_validator.dart
lib/pages/story_creation_page.dart         lib/utils/web_asset_helper.dart
lib/pages/swipe_analytics_page.dart        lib/widgets/auth_wrapper.dart
lib/pages/uploadPhotosPage.dart            lib/widgets/config_verification_widget.dart
lib/presentation/widgets/common/message_composer.dart (duplicate)
lib/resources/auth_method_BACKUP.dart      lib/widgets/liquid_glass_navbar.dart
lib/widgets/match_notification_badge.dart  lib/widgets/qr_scanner_page.dart (fake)
lib/widgets/snapchat_map.dart (fake)       lib/widgets/web_fallback_map.dart (fake)
```

**Other cleanup:**
- 329 `print` calls, some of which log PII. Replace them with a logger that is silent in release builds.
- 42 places use `BuildContext` after `await` without a `mounted` check. Biggest offenders: `story_edit_page.dart` (8), `profile.dart` (7), `uploadPhotosPage.dart` (5).
- 188 deprecated API uses (`withOpacity` and others).
- Business logic lives in `CloudinaryService` (matching, profile completion, swipes). Split it into `UserRepository`, `MatchRepository` and `MediaService`.
- Duplicate helpers: `_calculateAge` ×3, `_parseMessageType` ×2. `ChatService` doesn't use the `ChatMessage` model.
- Both the `location` and `geolocator` packages are included. Root docs (Mapbox, Google Maps, clustering, "LIVE" badge) describe features that don't exist.
- 591 build artifacts are tracked in git.
- The bundle ID and package name are still `com.example.patra_initial`, and the `pubspec.yaml` description is "A new Flutter project.".
- No real tests.

---

## 7. Recommended fix plan

### Phase 0: Stop the bleeding (do immediately)
1. Rotate all leaked secrets. Untrack `android/app/build/`, purge git history, and remove the Cloudinary secret from `config_service.dart`.
2. Deploy real Firestore rules (section 3.2) and enable App Check.
3. Delete `data_import_util.dart`, the mock data in `requests_service.dart`, the `test/connection` write, and the client-side story cleanup.
4. Replace the fake password reset with Firebase's email-link flow.
5. Make super-likes a request instead of a match.

### Phase 1: Make the core loop correct
1. **Auth:**
   - Use an `authStateChanges()` root router (`AuthWrapper`): not signed in → Login; signed in but unverified → Verify Email; profile incomplete → resume onboarding; otherwise → Main.
   - Create the account at step 1, and save each step as the user goes.
   - Remove the step-1 skip.
2. **One match schema.** Use a deterministic ID (`sortedUid1_sortedUid2`), created in a **transaction** that also deletes or consumes the like documents. Store only public profile fields, never email. Make `matchedAt` handling null-safe.
3. **Feed:** use server-side queries filtered by orientation and gender preference, a completed profile, and not-already-swiped/matched (keep a `swipedIds` subcollection), with pagination. Add an empty state.
4. **Safety features:** unmatch, block (hides both users from each other everywhere) and report (a `reports` collection plus an admin review process).
5. **Stories:** fuzz or zone locations; use server timestamps plus a Firestore TTL policy on `expiresAt`; add a Cloud Function that deletes the Cloudinary asset; make upload web-safe.
6. Move `MatchNotificationHandler` above the navigator and tie it to the auth state.

### Phase 2: Polish & reliability
- A single `ThemeData` with brand colours and fonts, one brand name, and shared button and input widgets with proper semantics.
- Remove or hide all fake UI (the AI badge, coming-soon buttons, fake settings, the Discover fake bar, test buttons).
- Fix the crashes: photo reorder, story camera lifecycle, iOS camera permission keys, QR with no photos, chat time headers, map markers not updating.
- Signup: keep-alive steps, a back-press confirmation, and loading/error states.
- Add `cached_network_image`, image compression, and chat pagination (`limit` plus load-more).
- Add FCM push notifications for matches and messages.
- Signed Cloudinary uploads through a Cloud Function, or switch to Firebase Storage, since `storage.rules` is already written.

### Phase 3: ML (optional, later)
- Fix ML1, ML5 and ML6. Add Firebase ID-token auth, turn off debug mode, and restrict CORS. Deploy to Cloud Run. Cache recommendations instead of scanning all users on each request.

### Phase 4: Engineering hygiene
- Delete the dead files (section 6), replace `print` with a logger, fix the `use_build_context_synchronously` warnings, and set a real bundle ID.
- Add tests for the match transaction, the auth router and the rules (Firebase emulator + `@firebase/rules-unit-testing`).
