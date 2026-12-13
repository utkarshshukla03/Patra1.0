/**
 * Patra Cloud Functions (need the Blaze plan; see README.md).
 *
 *   cleanupDeletedAccount  when an account is deleted, removes its photos
 *                          from Cloudinary and what others hold about it
 *                          (account_cleanup.js)
 *   pushOnMessage          push for a new chat message      (notifications.js)
 *   pushOnMatch            push for a new match
 *   pushOnLike             push for a new like
 *   pushOnSuperLike        push for a new super like
 *
 * The older email-code (OTP) functions are in otp.js and not deployed.
 */
const functionsV1 = require("firebase-functions/v1");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { setGlobalOptions } = require("firebase-functions/v2");
const { defineSecret } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

const cleanup = require("./account_cleanup");
const notifications = require("./notifications");

if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

// Firestore triggers must run in your database's region: set
// FUNCTIONS_REGION in functions/.env (see README.md).
const REGION = process.env.FUNCTIONS_REGION || "us-central1";
setGlobalOptions({ region: REGION, maxInstances: 10 });

const CLOUDINARY_API_KEY = defineSecret("CLOUDINARY_API_KEY");
const CLOUDINARY_API_SECRET = defineSecret("CLOUDINARY_API_SECRET");

// ---------- account deletion
// Auth "user deleted" events only exist as 1st-gen triggers.
exports.cleanupDeletedAccount = functionsV1
  .region(REGION)
  .runWith({
    secrets: [CLOUDINARY_API_KEY, CLOUDINARY_API_SECRET],
    timeoutSeconds: 540,
    memory: "512MB",
  })
  .auth.user()
  .onDelete(async (user) => {
    const result = await cleanup.cleanupAccount({
      db,
      uid: user.uid,
      userExists: (uid) => cleanup.authUserExists(admin.auth(), uid),
      cloudinary: cleanup.cloudinaryClient({
        apiKey: CLOUDINARY_API_KEY.value(),
        apiSecret: CLOUDINARY_API_SECRET.value(),
      }),
      log: (line) => logger.info(line),
    });
    if (result.status === "partial") {
      // Left in account_deletions/{uid}; run scripts/cleanup-deleted-accounts.js
      // to retry.
      logger.error(`cleanup incomplete for ${user.uid}`, result.errors);
    }
  });

// ---------- push notifications
const messaging = () => admin.messaging();
const logPush = (what, id) => (result) =>
  logger.info(`push ${what} ${id}: ${result.skipped || `sent ${result.sent}`}`);

exports.pushOnMessage = onDocumentCreated(
  "matches/{matchId}/messages/{messageId}",
  async (event) => {
    const result = await notifications.onMessageCreated({
      db,
      messaging: messaging(),
      matchId: event.params.matchId,
      message: event.data && event.data.data(),
    });
    logPush("message", event.params.messageId)(result);
  },
);

exports.pushOnMatch = onDocumentCreated("match_notifications/{id}", async (event) => {
  const result = await notifications.onMatchNotificationCreated({
    db,
    messaging: messaging(),
    notification: event.data && event.data.data(),
  });
  logPush("match", event.params.id)(result);
});

for (const [name, collection, superLike] of [
  ["pushOnLike", "likes", false],
  ["pushOnSuperLike", "super_likes", true],
]) {
  exports[name] = onDocumentCreated(`${collection}/{id}`, async (event) => {
    const result = await notifications.onLikeCreated({
      db,
      messaging: messaging(),
      like: event.data && event.data.data(),
      superLike,
    });
    logPush(collection, event.params.id)(result);
  });
}
