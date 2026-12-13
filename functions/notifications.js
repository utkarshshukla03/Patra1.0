/**
 * Push notifications (Firebase Cloud Messaging) for new matches, messages
 * and likes.
 *
 * Each person's devices and choices are in users/{uid}/private/notifications:
 *   {tokens: [..], matches: bool, messages: bool, likes: bool}
 * written by the app (lib/services/push_notification_service.dart). A
 * missing choice means on. Tokens FCM reports as dead are removed.
 *
 * Nothing is sent between people where either has blocked the other.
 */
const { FieldValue } = require("firebase-admin/firestore");

// Keep in sync with PushTopic in the app.
const TOPICS = { matches: "matches", messages: "messages", likes: "likes" };

const DEAD_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

const MAX_BODY = 120;

function displayName(profile) {
  const name = (profile && (profile.username || profile.name)) || "";
  const clean = String(name).trim().replace(/^@/, "");
  if (!clean) return "Someone";
  return clean[0].toUpperCase() + clean.slice(1);
}

function primaryPhoto(profile) {
  if (!profile) return "";
  if (Array.isArray(profile.photoUrls) && typeof profile.photoUrls[0] === "string") {
    return profile.photoUrls[0];
  }
  return typeof profile.photoUrl === "string" ? profile.photoUrl : "";
}

function shorten(text, max = MAX_BODY) {
  const flat = String(text || "").replace(/\s+/g, " ").trim();
  return flat.length > max ? flat.slice(0, max - 1).trimEnd() + "…" : flat;
}

// ---------- what each notification says

/** A new chat message. */
function messagePush({ matchId, message, sender }) {
  const isText = !message.type || message.type === "text";
  return {
    topic: TOPICS.messages,
    to: message.receiverId,
    from: message.senderId,
    title: displayName(sender),
    body: isText ? shorten(message.content) : "Sent a photo",
    data: {
      matchId,
      otherUserId: message.senderId,
      otherUserName: displayName(sender),
      otherUserPhoto: primaryPhoto(sender),
    },
    // Several messages from one chat replace each other on Android.
    tag: `chat_${matchId}`,
  };
}

/** A new match, from a match_notifications document. */
function matchPush(notification) {
  const name = displayName(notification.fromUserData);
  return {
    topic: TOPICS.matches,
    to: notification.toUserId,
    from: notification.fromUserId,
    title: "It's a match!",
    body: `You and ${name} liked each other. Say hi.`,
    data: {
      matchId: notification.matchId,
      otherUserId: notification.fromUserId,
      otherUserName: name,
      otherUserPhoto: primaryPhoto(notification.fromUserData),
    },
    tag: `match_${notification.matchId}`,
  };
}

/** A like or super like. Who it's from is shown in the app, not on the lock screen. */
function likePush(like, { superLike }) {
  return {
    topic: TOPICS.likes,
    to: like.toUserId,
    from: like.fromUserId,
    title: superLike ? "New super like" : "New like",
    body: superLike
      ? "Someone on campus super liked you. Open Patra to see who."
      : "Someone on campus liked you. Open Patra to see who.",
    data: {},
    tag: "likes",
  };
}

// ---------- sending

async function blockedEitherWay(db, a, b) {
  const [ab, ba] = await Promise.all([
    db.collection("blocks").doc(`${a}_${b}`).get(),
    db.collection("blocks").doc(`${b}_${a}`).get(),
  ]);
  return ab.exists || ba.exists;
}

/**
 * Sends [push] (from the builders above) if the receiver wants it.
 * @returns {Promise<{sent: number, skipped?: string}>}
 */
async function deliver({ db, messaging, push, log = console.log }) {
  if (!push.to || push.to === push.from) return { sent: 0, skipped: "no receiver" };
  if (push.from && (await blockedEitherWay(db, push.from, push.to))) {
    return { sent: 0, skipped: "blocked" };
  }

  const ref = db.doc(`users/${push.to}/private/notifications`);
  const settings = (await ref.get()).data() || {};
  if (settings[push.topic] === false) return { sent: 0, skipped: "turned off" };
  const tokens = [...new Set((settings.tokens || []).filter((t) => typeof t === "string" && t))];
  if (tokens.length === 0) return { sent: 0, skipped: "no devices" };

  const data = { topic: push.topic };
  for (const [key, value] of Object.entries(push.data || {})) {
    if (value != null) data[key] = String(value);
  }
  const response = await messaging.sendEachForMulticast({
    tokens,
    notification: { title: push.title, body: push.body },
    data,
    android: {
      priority: "high",
      notification: { tag: push.tag },
    },
    apns: {
      headers: { "apns-collapse-id": push.tag },
      payload: { aps: { sound: "default", "thread-id": push.tag } },
    },
  });

  const dead = [];
  response.responses.forEach((r, i) => {
    if (!r.success && DEAD_TOKEN_CODES.has(r.error && r.error.code)) dead.push(tokens[i]);
  });
  if (dead.length) {
    await ref.update({ tokens: FieldValue.arrayRemove(...dead) });
    log(`removed ${dead.length} dead token(s) for ${push.to}`);
  }
  return { sent: response.successCount };
}

// ---------- triggers' logic (index.js wires them up)

async function onMessageCreated({ db, messaging, matchId, message }) {
  if (!message || !message.receiverId || !message.senderId) return { sent: 0, skipped: "bad message" };
  const sender = (await db.collection("users").doc(message.senderId).get()).data();
  return deliver({ db, messaging, push: messagePush({ matchId, message, sender }) });
}

async function onMatchNotificationCreated({ db, messaging, notification }) {
  if (!notification || !notification.toUserId) return { sent: 0, skipped: "bad notification" };
  return deliver({ db, messaging, push: matchPush(notification) });
}

async function onLikeCreated({ db, messaging, like, superLike }) {
  if (!like || !like.toUserId || !like.fromUserId) return { sent: 0, skipped: "bad like" };
  // A like back makes a match, which has its own notification.
  const [a, b] = [like.fromUserId, like.toUserId].sort();
  const back = `${like.toUserId}_${like.fromUserId}`;
  const [match, likedBack, superLikedBack, passed] = await Promise.all([
    db.collection("matches").doc(`${a}_${b}`).get(),
    db.collection("likes").doc(back).get(),
    db.collection("super_likes").doc(back).get(),
    db.collection("dislikes").doc(back).get(),
  ]);
  if (match.exists || likedBack.exists || superLikedBack.exists) {
    return { sent: 0, skipped: "matched" };
  }
  // They already passed on this person; don't nudge them.
  if (passed.exists) return { sent: 0, skipped: "passed" };
  return deliver({ db, messaging, push: likePush(like, { superLike }) });
}

module.exports = {
  TOPICS,
  deliver,
  displayName,
  likePush,
  matchPush,
  messagePush,
  onLikeCreated,
  onMatchNotificationCreated,
  onMessageCreated,
  shorten,
};
