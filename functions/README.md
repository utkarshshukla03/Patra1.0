# Patra Cloud Functions

| Function | What it does |
| --- | --- |
| `cleanupDeletedAccount` | When an account is deleted: deletes its photos on Cloudinary and what other people hold about it (their likes of it, its chats, notifications, blocks, story views). [`account_cleanup.js`](account_cleanup.js) |
| `pushOnMessage`, `pushOnMatch`, `pushOnLike`, `pushOnSuperLike` | Push notifications, respecting each person's choices in Settings → Notifications. [`notifications.js`](notifications.js) |

Cloud Functions need the Firebase **Blaze** (pay-as-you-go) plan. At
college scale this should stay within the free allowance.

On the free **Spark** plan:
- Account cleanup: run [`scripts/cleanup-deleted-accounts.js`](scripts/cleanup-deleted-accounts.js)
  from your computer now and then (below). The app leaves a request in
  `account_deletions/{uid}` for every deleted account.
- Push notifications: these can't be sent without the functions. The
  app still registers devices and saves people's choices, so they start
  working once the functions are deployed.

The older email-code (OTP) verification functions are in [`otp.js`](otp.js).
They are **not deployed** (the app uses Firebase's verification link). See
the end of this file to turn them back on.

## Tests

```sh
cd functions && npm install && npm test
```

These test the logic against an in-memory Firestore and fake Cloudinary
and FCM, so they need neither the emulator nor credentials.

## Setup (Blaze)

1. Add to `firebase.json`:
   ```json
   "functions": {
     "source": "functions",
     "ignore": ["node_modules", "test", "scripts", ".git"]
   }
   ```
2. Set the region to your Firestore database's location (Firebase console
   → Firestore → the location shown above your data, e.g. `asia-south1` or
   `nam5` → `us-central1`). Firestore triggers must run in that region:
   ```sh
   echo "FUNCTIONS_REGION=asia-south1" > functions/.env
   ```
3. Set the Cloudinary Admin API key and secret (Cloudinary console →
   Settings → API Keys). These are server-only: never put them in the app.
   ```sh
   firebase functions:secrets:set CLOUDINARY_API_KEY
   firebase functions:secrets:set CLOUDINARY_API_SECRET
   ```
4. Deploy the rules and indexes first, then the functions:
   ```sh
   firebase deploy --only firestore:rules,firestore:indexes
   cd functions && npm install && cd ..
   firebase deploy --only functions
   ```

### Push notifications

**Android**: nothing more to do.

**iOS**:
1. In Xcode, open `ios/Runner.xcworkspace` → Runner target → Signing &
   Capabilities → **+ Capability** → **Push Notifications**. (Background
   Modes → Remote notifications is already in Info.plist.) This needs a
   paid Apple Developer account.
2. In the Apple Developer site create an **APNs key** (Keys → +, tick
   Apple Push Notifications service). Upload it in the Firebase console →
   Project settings → Cloud Messaging → Apple app configuration, with its
   Key ID and your Team ID.
3. Test on a real iPhone: the simulator doesn't get remote notifications.

**Web**: not set up (it needs a VAPID key and a service worker); the web
build simply doesn't register.

### Optional: tidy up old story views

Each story view is a document with an `expiresAt` time. To have Firestore
delete them automatically, add a TTL policy (Firebase console → Firestore →
Time-to-live → collection group `views`, field `expiresAt`). Without it
they stay but are never read once the story is gone.

## Account cleanup by hand (Spark, or to retry)

Needs a service account key (Firebase console → Project settings → Service
accounts → Generate new private key; keep it out of the repo) and the
Cloudinary key and secret:

```sh
cd functions && npm install
export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
export CLOUDINARY_API_KEY=...  CLOUDINARY_API_SECRET=...
node scripts/cleanup-deleted-accounts.js            # dry run: lists what it would delete
node scripts/cleanup-deleted-accounts.js --apply    # deletes
node scripts/cleanup-deleted-accounts.js --uid <uid> --apply   # one account, e.g. deleted in the console
```

It only touches accounts whose Firebase Auth user no longer exists. If the
Cloudinary keys are missing, it cleans Firestore and keeps the requests so
the photos can be deleted on a later run.

### What is and isn't deleted

- Deleted: the profile, private details, username, swipes made and
  received, matches with their messages (the other person's chat with them
  goes too), match notifications, blocks either way, stories and their
  views, views of others' stories, boost record, analytics.
- Photos: everything in the person's own Cloudinary folders
  (`patra_dating_app/users/{uid}/`, `patra_dating_app/stories/{uid}/`).
  Older profile photos in the shared `profile_images` folder are deleted
  only if they were on the person's profile and no one else's profile or
  story uses them.
- Kept: reports about the person, for moderation.

## Turning the OTP functions back on

Add `Object.assign(exports, require("./otp"));` to `index.js`, then:

```sh
firebase functions:secrets:set SMTP_PASS     # SMTP password / API key
firebase functions:secrets:set OTP_PEPPER    # any long random string
```

On deploy you'll be asked for `SMTP_HOST`, `SMTP_PORT` (465 or 587),
`SMTP_USER` and `MAIL_FROM`. Use a transactional provider with your own
sending domain (Brevo, SendGrid, Resend, Amazon SES) so codes reach college
inboxes. Limits: codes expire after 10 minutes, 1 email per minute, 5 per
hour, 5 wrong attempts per code.
