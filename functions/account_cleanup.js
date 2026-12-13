/**
 * Cleans up after a deleted Patra account.
 *
 * The app deletes what the account owns that the rules let it delete
 * (its profile, swipes, stories, ...), then deletes the Firebase Auth user.
 * What it can't do needs the Admin SDK and the Cloudinary API secret, so it
 * runs here:
 *
 *   - photos on Cloudinary: everything under the person's own folders
 *     (patra_dating_app/users/{uid}/ and patra_dating_app/stories/{uid}/),
 *     plus older profile photos in the shared profile_images folder that
 *     were on their profile and that no one else's profile or story uses;
 *   - what other people hold about them: likes, super likes and passes
 *     they received, the matches and chats they were in, notifications,
 *     blocks either way, and their views of others' stories;
 *   - anything the app missed, if it was interrupted.
 *
 * Reports about the person are kept for moderation.
 *
 * It runs only once the Auth user no longer exists, so it can't be used to
 * wipe a live account. Two ways to run it (see README.md):
 *   - the `cleanupDeletedAccount` Cloud Function (Blaze plan) runs it when
 *     an Auth user is deleted;
 *   - scripts/cleanup-deleted-accounts.js runs it by hand (Spark plan) for
 *     every request the app left in account_deletions/{uid}.
 */

// Keep in sync with lib/services/cloudinary_service.dart.
const CLOUD_NAME = process.env.CLOUDINARY_CLOUD_NAME || "dugh2jryo";
const ROOT_FOLDER = "patra_dating_app";
const LEGACY_PROFILE_FOLDER = `${ROOT_FOLDER}/profile_images/`;

const userFolders = (uid) => [
  `${ROOT_FOLDER}/users/${uid}/`,
  `${ROOT_FOLDER}/stories/${uid}/`,
];

/**
 * The public id of an image in our Cloudinary cloud, from its delivery URL,
 * or null if the URL isn't one of ours.
 *   https://res.cloudinary.com/<cloud>/image/upload/v123/<folder>/<name>.jpg
 *   -> <folder>/<name>
 */
function publicIdFromUrl(url, cloudName = CLOUD_NAME) {
  let parsed;
  try {
    parsed = new URL(url);
  } catch {
    return null;
  }
  if (parsed.hostname !== "res.cloudinary.com") return null;
  const parts = parsed.pathname.split("/").filter(Boolean);
  if (parts.length < 4 || parts[0] !== cloudName || parts[1] !== "image" || parts[2] !== "upload") {
    return null;
  }
  let rest = parts.slice(3);
  // Anything before the version is a transformation.
  const version = rest.findIndex((p) => /^v\d+$/.test(p));
  if (version >= 0) rest = rest.slice(version + 1);
  if (rest.length === 0) return null;
  const last = rest[rest.length - 1];
  const dot = last.lastIndexOf(".");
  if (dot > 0) rest[rest.length - 1] = last.slice(0, dot);
  try {
    return rest.map(decodeURIComponent).join("/");
  } catch {
    return null;
  }
}

/** The photo URLs on a profile document ({photoUrls, photoUrl}). */
function photosOf(data) {
  if (!data) return [];
  const urls = Array.isArray(data.photoUrls) ? [...data.photoUrls] : [];
  if (data.photoUrl) urls.push(data.photoUrl);
  return urls.filter((u) => typeof u === "string" && u.trim());
}

/**
 * A small Cloudinary Admin API client (images only). Needs the API key and
 * secret, which must never be in the app.
 */
function cloudinaryClient({ apiKey, apiSecret, cloudName = CLOUD_NAME, fetchImpl = fetch }) {
  if (!apiKey || !apiSecret) return null;
  const base = `https://api.cloudinary.com/v1_1/${cloudName}/resources/image/upload`;
  const auth = "Basic " + Buffer.from(`${apiKey}:${apiSecret}`).toString("base64");

  // Cloudinary deletes up to 1000 per call and says `partial` if there's more.
  async function destroy(params) {
    let deleted = 0;
    for (let round = 0; round < 50; round++) {
      const res = await fetchImpl(`${base}?${params}`, {
        method: "DELETE",
        headers: { Authorization: auth },
      });
      if (!res.ok) {
        throw new Error(`Cloudinary ${res.status}: ${await res.text()}`);
      }
      const body = await res.json();
      deleted += Object.values(body.deleted || {}).filter((v) => v === "deleted").length;
      if (!body.partial) return deleted;
    }
    throw new Error("Cloudinary: too many rounds");
  }

  return {
    deleteByPrefix(prefix) {
      return destroy(new URLSearchParams({ prefix }));
    },
    deletePublicIds(ids) {
      const params = new URLSearchParams();
      for (const id of ids) params.append("public_ids[]", id);
      return destroy(params);
    },
  };
}

/** Whether a Firebase Auth user still exists. */
async function authUserExists(auth, uid) {
  try {
    await auth.getUser(uid);
    return true;
  } catch (e) {
    if (e.code === "auth/user-not-found") return false;
    throw e;
  }
}

/**
 * Deletes everything left behind by the deleted account [uid].
 *
 * @param {object} o
 * @param {FirebaseFirestore.Firestore} o.db  Admin Firestore.
 * @param {string} o.uid
 * @param {(uid: string) => Promise<boolean>} o.userExists
 * @param {ReturnType<typeof cloudinaryClient>} o.cloudinary  null to skip photos.
 * @param {boolean} [o.dryRun]  only count what would be deleted.
 * @param {(line: string) => void} [o.log]
 * @returns {Promise<{status: string, counts: object, errors: string[]}>}
 *   status: "skipped" (the account still exists), "done", or "partial"
 *   (something failed; the request is kept so it can be run again).
 */
async function cleanupAccount({ db, uid, userExists, cloudinary, dryRun = false, log = console.log }) {
  if (!uid || typeof uid !== "string" || uid.includes("/")) {
    throw new Error(`Bad uid: ${uid}`);
  }
  if (await userExists(uid)) {
    log(`skip ${uid}: the account still exists`);
    return { status: "skipped", counts: {}, errors: [] };
  }

  const counts = {};
  const errors = [];
  const count = (label, n = 1) => (counts[label] = (counts[label] || 0) + n);
  const step = async (label, fn) => {
    try {
      await fn();
    } catch (e) {
      errors.push(`${label}: ${e.message || e}`);
      log(`error ${uid} ${label}: ${e.message || e}`);
    }
  };

  async function deleteRef(label, ref, { recursive = false } = {}) {
    count(label);
    if (dryRun) return;
    if (recursive) await db.recursiveDelete(ref);
    else await ref.delete();
  }

  async function deleteWhere(label, query, options) {
    const snapshot = await query.get();
    for (const doc of snapshot.docs) await deleteRef(label, doc.ref, options);
  }

  const request = db.collection("account_deletions").doc(uid);
  const user = db.collection("users").doc(uid);

  // Photo URLs: from the request the app left, and from the profile in case
  // the app never got to delete it.
  const [requestSnap, userSnap] = await Promise.all([request.get(), user.get()]);
  const photoUrls = [...new Set([...photosOf(requestSnap.data()), ...photosOf(userSnap.data())])];

  // ---- Firestore
  for (const collection of ["likes", "super_likes", "dislikes", "like_requests"]) {
    for (const field of ["fromUserId", "toUserId"]) {
      await step(collection, () =>
        deleteWhere(collection, db.collection(collection).where(field, "==", uid)));
    }
  }
  for (const field of ["toUserId", "fromUserId"]) {
    await step("match_notifications", () =>
      deleteWhere("match_notifications",
        db.collection("match_notifications").where(field, "==", uid)));
  }
  for (const field of ["blockerId", "blockedId"]) {
    await step("blocks", () =>
      deleteWhere("blocks", db.collection("blocks").where(field, "==", uid)));
  }
  // Matches go with their messages, so the other person's chat goes too.
  for (const field of ["user1Id", "user2Id"]) {
    await step("matches", () =>
      deleteWhere("matches", db.collection("matches").where(field, "==", uid), { recursive: true }));
  }
  await step("stories", () =>
    deleteWhere("stories", db.collection("stories").where("userId", "==", uid), { recursive: true }));
  await step("story views", () =>
    deleteWhere("story views", db.collectionGroup("views").where("viewerId", "==", uid)));
  await step("usernames", () =>
    deleteWhere("usernames", db.collection("usernames").where("uid", "==", uid)));
  for (const collection of ["boosts", "user_analytics", "email_otps"]) {
    await step(collection, async () => {
      const ref = db.collection(collection).doc(uid);
      if ((await ref.get()).exists) await deleteRef(collection, ref, { recursive: true });
    });
  }
  await step("users", async () => {
    // Also removes users/{uid}/private.
    if (userSnap.exists || !(await user.collection("private").limit(1).get()).empty) {
      await deleteRef("users", user, { recursive: true });
    }
  });

  // ---- Cloudinary
  if (!cloudinary) {
    errors.push("photos: no Cloudinary API key and secret");
    log(`warn ${uid}: photos not deleted (no Cloudinary API key and secret)`);
  } else {
    for (const prefix of userFolders(uid)) {
      await step(`photos ${prefix}`, async () => {
        if (dryRun) return log(`dry   would delete Cloudinary images under ${prefix}`);
        count("photos (own folders)", await cloudinary.deleteByPrefix(prefix));
      });
    }
    await step("photos (older)", async () => {
      const ids = [];
      for (const url of photoUrls) {
        const id = publicIdFromUrl(url);
        // Only the shared folder older photos were uploaded to; anything in
        // someone's own folder is handled above.
        if (!id || !id.startsWith(LEGACY_PROFILE_FOLDER)) continue;
        if (await usedByOthers(db, url, uid)) {
          log(`keep  ${id}: someone else uses it`);
          continue;
        }
        ids.push(id);
      }
      if (ids.length === 0) return;
      if (dryRun) {
        count("photos (older)", ids.length);
        return log(`dry   would delete ${ids.join(", ")}`);
      }
      count("photos (older)", await cloudinary.deletePublicIds(ids));
    });
  }

  // ---- Done: forget the request (it holds photo URLs), or note the failure.
  const status = errors.length ? "partial" : "done";
  if (!dryRun) {
    if (status === "done") {
      await request.delete();
    } else {
      await request.set(
        { status, errors, lastAttemptAt: new Date() },
        { merge: true },
      );
    }
  }
  log(`${dryRun ? "dry " : ""}${status} ${uid} ${JSON.stringify(counts)}`);
  return { status, counts, errors };
}

/** Whether a profile or story other than [uid]'s still shows [url]. */
async function usedByOthers(db, url, uid) {
  const checks = [
    db.collection("users").where("photoUrls", "array-contains", url).limit(2),
    db.collection("users").where("photoUrl", "==", url).limit(2),
    db.collection("stories").where("storyImage", "==", url).limit(2),
  ];
  for (const query of checks) {
    const snapshot = await query.get();
    if (snapshot.docs.some((doc) => doc.id !== uid && doc.get("userId") !== uid)) return true;
  }
  return false;
}

module.exports = {
  CLOUD_NAME,
  LEGACY_PROFILE_FOLDER,
  authUserExists,
  cleanupAccount,
  cloudinaryClient,
  photosOf,
  publicIdFromUrl,
  userFolders,
};
