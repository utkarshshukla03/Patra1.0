/**
 * Patra Cloud Functions: college email verification by one-time code (OTP).
 *
 * Firebase Auth can only verify emails with a link, so codes are handled
 * here: the app calls `sendEmailOtp` to email a 6-digit code to the user's
 * @thapar.edu address, then `verifyEmailOtp` with the code. On success the
 * account is marked `emailVerified` via the Admin SDK, which is what the
 * app (AuthGate) and firestore.rules (`email_verified == true`) check.
 *
 * Codes are stored only as an HMAC in `email_otps/{uid}`, which clients can't
 * read or write (default-deny in firestore.rules).
 *
 * Not deployed: index.js doesn't export these. To use them, add
 *   Object.assign(exports, require("./otp"));
 * to index.js.
 *
 * Config (see functions/README.md):
 *   params:  SMTP_HOST, SMTP_PORT, SMTP_USER, MAIL_FROM
 *   secrets: SMTP_PASS, OTP_PEPPER
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret, defineString } = require("firebase-functions/params");
const admin = require("firebase-admin");
const crypto = require("crypto");
const nodemailer = require("nodemailer");

if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

const SMTP_HOST = defineString("SMTP_HOST");
const SMTP_PORT = defineString("SMTP_PORT", { default: "465" });
const SMTP_USER = defineString("SMTP_USER");
const MAIL_FROM = defineString("MAIL_FROM");
const SMTP_PASS = defineSecret("SMTP_PASS");
const OTP_PEPPER = defineSecret("OTP_PEPPER");

// Keep in sync with ProfileUtils.collegeDomain and firestore.rules.
const COLLEGE_EMAIL = /^[a-z0-9._%+-]+@thapar\.edu$/;

const CODE_TTL_MS = 10 * 60 * 1000; // code valid for 10 minutes
const RESEND_COOLDOWN_MS = 60 * 1000; // one email per minute
const MAX_SENDS_PER_HOUR = 5;
const MAX_ATTEMPTS = 5; // wrong guesses per code

function hashCode(uid, code) {
  return crypto
    .createHmac("sha256", OTP_PEPPER.value())
    .update(`${uid}:${code}`)
    .digest("hex");
}

async function collegeUser(auth) {
  if (!auth) {
    throw new HttpsError("unauthenticated", "Please sign in first.");
  }
  const user = await admin.auth().getUser(auth.uid);
  const email = (user.email || "").trim().toLowerCase();
  if (!COLLEGE_EMAIL.test(email)) {
    throw new HttpsError(
      "failed-precondition",
      "Patra is only for @thapar.edu email addresses."
    );
  }
  return { user, email };
}

exports.sendEmailOtp = onCall(
  { secrets: [SMTP_PASS, OTP_PEPPER] },
  async (request) => {
    const { user, email } = await collegeUser(request.auth);
    if (user.emailVerified) return { alreadyVerified: true };

    const ref = db.collection("email_otps").doc(user.uid);
    const code = crypto.randomInt(0, 1000000).toString().padStart(6, "0");
    const now = Date.now();

    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const data = snap.exists ? snap.data() : {};

      const lastSentAt = data.lastSentAt || 0;
      if (now - lastSentAt < RESEND_COOLDOWN_MS) {
        const wait = Math.ceil((RESEND_COOLDOWN_MS - (now - lastSentAt)) / 1000);
        throw new HttpsError(
          "resource-exhausted",
          `Please wait ${wait}s before requesting another code.`,
          { retryAfterSeconds: wait }
        );
      }

      const windowStart =
        now - (data.sendWindowStart || 0) < 60 * 60 * 1000
          ? data.sendWindowStart
          : now;
      const sendCount = windowStart === data.sendWindowStart ? (data.sendCount || 0) : 0;
      if (sendCount >= MAX_SENDS_PER_HOUR) {
        throw new HttpsError(
          "resource-exhausted",
          "Too many codes requested. Please try again in an hour."
        );
      }

      tx.set(ref, {
        codeHash: hashCode(user.uid, code),
        expiresAt: now + CODE_TTL_MS,
        attempts: 0,
        lastSentAt: now,
        sendWindowStart: windowStart,
        sendCount: sendCount + 1,
      });
    });

    try {
      const transporter = nodemailer.createTransport({
        host: SMTP_HOST.value(),
        port: Number(SMTP_PORT.value()),
        secure: Number(SMTP_PORT.value()) === 465,
        auth: { user: SMTP_USER.value(), pass: SMTP_PASS.value() },
      });
      await transporter.sendMail({
        from: MAIL_FROM.value(),
        to: email,
        subject: `${code} is your Patra verification code`,
        text:
          `Your Patra verification code is ${code}.\n\n` +
          "It expires in 10 minutes. If you didn't sign up for Patra, " +
          "you can ignore this email.",
        html:
          `<p>Your Patra verification code is</p>` +
          `<p style="font-size:28px;font-weight:bold;letter-spacing:6px">${code}</p>` +
          `<p>It expires in 10 minutes. If you didn't sign up for Patra, ` +
          `you can ignore this email.</p>`,
      });
    } catch (err) {
      console.error("Failed to send OTP email", err);
      // Let the user retry immediately instead of waiting for the cooldown.
      await ref.update({ lastSentAt: 0 });
      throw new HttpsError(
        "internal",
        "Could not send the code. Please try again."
      );
    }

    return {
      sent: true,
      expiresInSeconds: CODE_TTL_MS / 1000,
      resendInSeconds: RESEND_COOLDOWN_MS / 1000,
    };
  }
);

exports.verifyEmailOtp = onCall({ secrets: [OTP_PEPPER] }, async (request) => {
  const { user } = await collegeUser(request.auth);
  if (user.emailVerified) return { verified: true };

  const code = String((request.data && request.data.code) || "").trim();
  if (!/^\d{6}$/.test(code)) {
    throw new HttpsError("invalid-argument", "Enter the 6-digit code.");
  }

  const ref = db.collection("email_otps").doc(user.uid);
  const matched = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "No active code. Please request a new one."
      );
    }
    const data = snap.data();
    if (Date.now() > data.expiresAt) {
      throw new HttpsError(
        "deadline-exceeded",
        "This code has expired. Please request a new one."
      );
    }
    if (data.attempts >= MAX_ATTEMPTS) {
      throw new HttpsError(
        "resource-exhausted",
        "Too many wrong attempts. Please request a new code."
      );
    }

    const expected = Buffer.from(data.codeHash, "hex");
    const actual = Buffer.from(hashCode(user.uid, code), "hex");
    const ok =
      expected.length === actual.length &&
      crypto.timingSafeEqual(expected, actual);

    if (ok) {
      tx.delete(ref);
    } else {
      tx.update(ref, { attempts: data.attempts + 1 });
    }
    return { ok, remaining: MAX_ATTEMPTS - data.attempts - 1 };
  });

  if (!matched.ok) {
    throw new HttpsError(
      "invalid-argument",
      matched.remaining > 0
        ? `Incorrect code. ${matched.remaining} attempt(s) left.`
        : "Incorrect code. Please request a new one.",
      { remainingAttempts: Math.max(matched.remaining, 0) }
    );
  }

  await admin.auth().updateUser(user.uid, { emailVerified: true });
  return { verified: true };
});
