# Patra Cloud Functions

> **Not in use.** The app now verifies college emails with Firebase Auth's
> built-in verification link (works on the free Spark plan), and boosts are
> enforced by `firestore.rules`. This code-based (OTP) flow is kept for
> reference in case the project moves to the Blaze plan; it is not listed in
> `firebase.json`, so `firebase deploy` skips it.

`sendEmailOtp` and `verifyEmailOtp` verify that a user owns their
`@thapar.edu` address by emailing a 6-digit code. On success the Firebase Auth
account is marked `emailVerified`, which the app and `firestore.rules` require.

Limits: codes expire after 10 minutes, 1 email per minute, 5 per hour,
5 wrong attempts per code. Codes are stored only as an HMAC in
`email_otps/{uid}` (not readable by clients).

## Setup

Cloud Functions need the Firebase **Blaze** (pay-as-you-go) plan. At college
scale this stays within the free tier.

1. Add to your `firebase.json`:
   ```json
   "functions": { "source": "functions" }
   ```
2. Install dependencies:
   ```sh
   cd functions && npm install
   ```
3. Choose an email provider with SMTP. A transactional provider with your own
   sending domain (Brevo, SendGrid, Resend, Amazon SES) lands in college
   inboxes far more reliably than a personal Gmail account. Then set the
   secrets:
   ```sh
   firebase functions:secrets:set SMTP_PASS     # SMTP password / API key
   firebase functions:secrets:set OTP_PEPPER    # any long random string
   ```
   On the first deploy you'll be asked for `SMTP_HOST`, `SMTP_PORT`
   (465 or 587), `SMTP_USER` and `MAIL_FROM` (e.g. `Patra <no-reply@yourdomain>`);
   they are saved to `functions/.env.<project-id>`.
4. Deploy:
   ```sh
   firebase deploy --only functions
   ```
5. Optional: ask the college IT team to allowlist your sending domain so codes
   don't land in spam.
