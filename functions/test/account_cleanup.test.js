// Run: cd functions && npm test
const assert = require("node:assert/strict");
const { describe, test } = require("node:test");
const {
  cleanupAccount,
  cloudinaryClient,
  publicIdFromUrl,
} = require("../account_cleanup");
const { FakeFirestore } = require("./fake_firestore");

const CDN = "https://res.cloudinary.com/dugh2jryo/image/upload";
const ME = "gone";
const A = "asha";
const B = "bilal";

const legacyMine = `${CDN}/v1700000000/patra_dating_app/profile_images/abc123.jpg`;
const legacyShared = `${CDN}/v1700000000/patra_dating_app/profile_images/shared9.jpg`;
const ownFolder = `${CDN}/v1700000001/patra_dating_app/users/${ME}/profile/new1.jpg`;
const someoneElses = `${CDN}/v1700000001/patra_dating_app/users/${A}/profile/hers.jpg`;
const otherCloud = "https://res.cloudinary.com/someoneelse/image/upload/v1/patra_dating_app/profile_images/x.jpg";

describe("publicIdFromUrl", () => {
  test("reads the public id from a delivery URL", () => {
    assert.equal(publicIdFromUrl(legacyMine), "patra_dating_app/profile_images/abc123");
    assert.equal(
      publicIdFromUrl(`${CDN}/w_200,h_200,c_fill/v12/patra_dating_app/stories/u1/1_s.png`),
      "patra_dating_app/stories/u1/1_s",
    );
    assert.equal(publicIdFromUrl(`${CDN}/patra_dating_app/a%20b.jpg`), "patra_dating_app/a b");
  });

  test("ignores other clouds, hosts and junk", () => {
    assert.equal(publicIdFromUrl(otherCloud), null);
    assert.equal(publicIdFromUrl("https://example.com/dugh2jryo/image/upload/v1/x.jpg"), null);
    assert.equal(publicIdFromUrl("not a url"), null);
    assert.equal(publicIdFromUrl(`${CDN}/v1`), null);
  });
});

function fakeCloudinary() {
  const calls = { prefixes: [], ids: [] };
  return {
    calls,
    async deleteByPrefix(prefix) {
      calls.prefixes.push(prefix);
      return 2;
    },
    async deletePublicIds(ids) {
      calls.ids.push(...ids);
      return ids.length;
    },
  };
}

function seed() {
  return new FakeFirestore({
    [`account_deletions/${ME}`]: {
      uid: ME,
      // Someone else's photo listed too: must not be deleted.
      photoUrls: [legacyMine, legacyShared, ownFolder, someoneElses, otherCloud],
      photoUrl: "",
    },
    // Left over because the app was interrupted.
    [`users/${ME}`]: { uid: ME, photoUrls: [legacyMine] },
    [`users/${ME}/private/details`]: { email: "x@thapar.edu" },
    [`usernames/gone`]: { uid: ME },
    [`users/${A}`]: { uid: A, photoUrls: [legacyShared, someoneElses] },
    [`likes/${A}_${ME}`]: { fromUserId: A, toUserId: ME },
    [`likes/${A}_${B}`]: { fromUserId: A, toUserId: B },
    [`super_likes/${B}_${ME}`]: { fromUserId: B, toUserId: ME },
    [`dislikes/${B}_${ME}`]: { fromUserId: B, toUserId: ME },
    [`matches/${A}_${ME}`]: { user1Id: A, user2Id: ME, isActive: false },
    [`matches/${A}_${ME}/messages/m1`]: { senderId: A, receiverId: ME },
    [`matches/${A}_${B}`]: { user1Id: A, user2Id: B },
    [`matches/${A}_${B}/messages/m2`]: { senderId: A, receiverId: B },
    [`match_notifications/${A}_${ME}_${A}`]: { fromUserId: ME, toUserId: A },
    [`blocks/${B}_${ME}`]: { blockerId: B, blockedId: ME },
    [`stories/s1`]: { userId: ME },
    [`stories/s1/views/${A}`]: { viewerId: A },
    [`stories/s2`]: { userId: A },
    [`stories/s2/views/${ME}`]: { viewerId: ME },
    [`stories/s2/views/${B}`]: { viewerId: B },
    [`boosts/${ME}`]: { totalBoosts: 1 },
    [`reports/r1`]: { reporterId: A, reportedUserId: ME },
  });
}

const gone = async () => false;
const quiet = () => {};

describe("cleanupAccount", () => {
  test("does nothing while the account still exists", async () => {
    const db = seed();
    const cloudinary = fakeCloudinary();
    const result = await cleanupAccount({
      db, uid: ME, userExists: async () => true, cloudinary, log: quiet,
    });
    assert.equal(result.status, "skipped");
    assert.deepEqual(db.deleted, []);
    assert.deepEqual(cloudinary.calls, { prefixes: [], ids: [] });
  });

  test("removes what others hold about the account, and its photos", async () => {
    const db = seed();
    const cloudinary = fakeCloudinary();
    const result = await cleanupAccount({ db, uid: ME, userExists: gone, cloudinary, log: quiet });
    assert.equal(result.status, "done", result.errors.join("; "));

    for (const path of [
      `likes/${A}_${ME}`,
      `super_likes/${B}_${ME}`,
      `dislikes/${B}_${ME}`,
      `matches/${A}_${ME}`,
      `matches/${A}_${ME}/messages/m1`,
      `match_notifications/${A}_${ME}_${A}`,
      `blocks/${B}_${ME}`,
      `stories/s1`,
      `stories/s1/views/${A}`,
      `stories/s2/views/${ME}`,
      `boosts/${ME}`,
      `users/${ME}`,
      `users/${ME}/private/details`,
      `usernames/gone`,
      `account_deletions/${ME}`,
    ]) {
      assert.ok(!db.has(path), `${path} should be deleted`);
    }
    for (const path of [
      `likes/${A}_${B}`,
      `matches/${A}_${B}`,
      `matches/${A}_${B}/messages/m2`,
      `stories/s2`,
      `stories/s2/views/${B}`,
      `users/${A}`,
      `reports/r1`,
    ]) {
      assert.ok(db.has(path), `${path} should be kept`);
    }

    assert.deepEqual(cloudinary.calls.prefixes, [
      `patra_dating_app/users/${ME}/`,
      `patra_dating_app/stories/${ME}/`,
    ]);
    // Only the old shared-folder photo nobody else uses. Not Asha's photo,
    // not the one on Asha's profile, not another cloud's.
    assert.deepEqual(cloudinary.calls.ids, ["patra_dating_app/profile_images/abc123"]);
  });

  test("a dry run deletes nothing", async () => {
    const db = seed();
    const cloudinary = fakeCloudinary();
    const result = await cleanupAccount({
      db, uid: ME, userExists: gone, cloudinary, dryRun: true, log: quiet,
    });
    assert.equal(result.status, "done");
    assert.deepEqual(db.deleted, []);
    assert.deepEqual(cloudinary.calls, { prefixes: [], ids: [] });
    assert.ok(result.counts.likes >= 1);
    assert.equal(result.counts["photos (older)"], 1);
  });

  test("without Cloudinary keys it cleans Firestore and keeps the request", async () => {
    const db = seed();
    const result = await cleanupAccount({ db, uid: ME, userExists: gone, cloudinary: null, log: quiet });
    assert.equal(result.status, "partial");
    assert.ok(!db.has(`likes/${A}_${ME}`));
    const request = db.docs.get(`account_deletions/${ME}`);
    assert.equal(request.status, "partial");
    assert.ok(request.photoUrls.includes(legacyMine), "photo URLs kept for a later run");
  });

  test("rejects a uid that looks like a path", async () => {
    await assert.rejects(
      cleanupAccount({ db: seed(), uid: "a/b", userExists: gone, cloudinary: null, log: quiet }),
    );
  });
});

describe("cloudinaryClient", () => {
  test("needs a key and secret", () => {
    assert.equal(cloudinaryClient({ apiKey: "", apiSecret: "s" }), null);
  });

  test("deletes by prefix, following partial results", async () => {
    const requests = [];
    const replies = [
      { deleted: { a: "deleted", b: "deleted" }, partial: true },
      { deleted: { c: "deleted", d: "not_found" }, partial: false },
    ];
    const client = cloudinaryClient({
      apiKey: "key",
      apiSecret: "secret",
      fetchImpl: async (url, init) => {
        requests.push({ url, init });
        return { ok: true, json: async () => replies.shift() };
      },
    });
    const deleted = await client.deleteByPrefix("patra_dating_app/users/u1/");
    assert.equal(deleted, 3);
    assert.equal(requests.length, 2);
    assert.equal(requests[0].init.method, "DELETE");
    assert.match(requests[0].url, /^https:\/\/api\.cloudinary\.com\/v1_1\/dugh2jryo\/resources\/image\/upload\?prefix=patra_dating_app%2Fusers%2Fu1%2F$/);
    assert.equal(
      requests[0].init.headers.Authorization,
      "Basic " + Buffer.from("key:secret").toString("base64"),
    );
  });

  test("reports API errors", async () => {
    const client = cloudinaryClient({
      apiKey: "k",
      apiSecret: "s",
      fetchImpl: async () => ({ ok: false, status: 401, text: async () => "bad key" }),
    });
    await assert.rejects(client.deletePublicIds(["x"]), /401/);
  });
});
