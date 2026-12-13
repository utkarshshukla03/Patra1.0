// Run: cd functions && npm test
const assert = require("node:assert/strict");
const { describe, test } = require("node:test");
const n = require("../notifications");
const { FakeFirestore } = require("./fake_firestore");

function fakeMessaging({ failing = {} } = {}) {
  const sent = [];
  return {
    sent,
    async sendEachForMulticast(message) {
      sent.push(message);
      const responses = message.tokens.map((t) =>
        failing[t] ? { success: false, error: { code: failing[t] } } : { success: true });
      return { successCount: responses.filter((r) => r.success).length, responses };
    },
  };
}

const settings = (uid, data) => ({ [`users/${uid}/private/notifications`]: data });

describe("what notifications say", () => {
  test("a message shows the sender and a short preview", () => {
    const push = n.messagePush({
      matchId: "a_b",
      message: { senderId: "a", receiverId: "b", content: "hey  there\nhow are you", type: "text" },
      sender: { username: "riya", photoUrls: ["https://x/p.jpg"] },
    });
    assert.equal(push.title, "Riya");
    assert.equal(push.body, "hey there how are you");
    assert.equal(push.to, "b");
    assert.deepEqual(push.data, {
      matchId: "a_b",
      otherUserId: "a",
      otherUserName: "Riya",
      otherUserPhoto: "https://x/p.jpg",
    });
  });

  test("a photo message doesn't show a URL", () => {
    const push = n.messagePush({
      matchId: "a_b",
      message: { senderId: "a", receiverId: "b", content: "https://res.cloudinary.com/...", type: "image" },
      sender: {},
    });
    assert.equal(push.title, "Someone");
    assert.equal(push.body, "Sent a photo");
  });

  test("long messages are shortened", () => {
    assert.equal(n.shorten("x".repeat(300)).length, 120);
    assert.ok(n.shorten("x".repeat(300)).endsWith("…"));
  });

  test("likes don't say who on the lock screen", () => {
    const push = n.likePush({ fromUserId: "a", toUserId: "b" }, { superLike: true });
    assert.equal(push.title, "New super like");
    assert.doesNotMatch(push.body, /\ba\b/);
    assert.deepEqual(push.data, {});
  });
});

describe("deliver", () => {
  const push = n.matchPush({
    matchId: "a_b", fromUserId: "a", toUserId: "b", fromUserData: { username: "asha" },
  });

  test("sends to every device with the topic in the data", async () => {
    const db = new FakeFirestore(settings("b", { tokens: ["t1", "t2", "t1"] }));
    const messaging = fakeMessaging();
    const result = await n.deliver({ db, messaging, push, log: () => {} });
    assert.equal(result.sent, 2);
    const [message] = messaging.sent;
    assert.deepEqual(message.tokens, ["t1", "t2"]);
    assert.equal(message.notification.title, "It's a match!");
    assert.equal(message.notification.body, "You and Asha liked each other. Say hi.");
    assert.equal(message.data.topic, "matches");
    assert.equal(message.data.otherUserId, "a");
  });

  test("respects a topic turned off", async () => {
    const db = new FakeFirestore(settings("b", { tokens: ["t1"], matches: false }));
    const messaging = fakeMessaging();
    const result = await n.deliver({ db, messaging, push });
    assert.equal(result.skipped, "turned off");
    assert.equal(messaging.sent.length, 0);
  });

  test("sends nothing between people who blocked each other", async () => {
    const db = new FakeFirestore({
      ...settings("b", { tokens: ["t1"] }),
      "blocks/b_a": { blockerId: "b", blockedId: "a" },
    });
    const messaging = fakeMessaging();
    assert.equal((await n.deliver({ db, messaging, push })).skipped, "blocked");
    assert.equal(messaging.sent.length, 0);
  });

  test("no devices, nothing sent", async () => {
    const db = new FakeFirestore();
    assert.equal((await n.deliver({ db, messaging: fakeMessaging(), push })).skipped, "no devices");
  });

  test("removes tokens FCM says are dead", async () => {
    const db = new FakeFirestore(settings("b", { tokens: ["good", "dead"] }));
    const messaging = fakeMessaging({
      failing: { dead: "messaging/registration-token-not-registered" },
    });
    const result = await n.deliver({ db, messaging, push, log: () => {} });
    assert.equal(result.sent, 1);
    assert.equal(db.updates.length, 1);
    assert.equal(db.updates[0].path, "users/b/private/notifications");
  });
});

describe("likes", () => {
  const like = { fromUserId: "a", toUserId: "b" };

  test("a first like notifies", async () => {
    const db = new FakeFirestore(settings("b", { tokens: ["t"] }));
    const messaging = fakeMessaging();
    const result = await n.onLikeCreated({ db, messaging, like, superLike: false });
    assert.equal(result.sent, 1);
    assert.equal(messaging.sent[0].data.topic, "likes");
  });

  test("a like back is a match, which has its own notification", async () => {
    const db = new FakeFirestore({ ...settings("b", { tokens: ["t"] }), "likes/b_a": like });
    const result = await n.onLikeCreated({ db, messaging: fakeMessaging(), like, superLike: false });
    assert.equal(result.skipped, "matched");
  });

  test("no nudge about someone they already passed on", async () => {
    const db = new FakeFirestore({ ...settings("b", { tokens: ["t"] }), "dislikes/b_a": {} });
    const result = await n.onLikeCreated({ db, messaging: fakeMessaging(), like, superLike: false });
    assert.equal(result.skipped, "passed");
  });
});
