// Story views are private to the story's owner: they live in
// stories/{id}/views/{viewerUid}, not in a viewedBy list on the story.
// Run: cd firestore-tests && npm install && npm test   (needs Java)
import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  Timestamp,
  collection,
  collectionGroup,
  deleteDoc,
  doc,
  getCountFromServer,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from "firebase/firestore";

let env;
const OWNER = "olivia";
const VIEWER = "victor";
const OTHER = "oscar";
const STORY = "story1";

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-patra",
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});
after(() => env.cleanup());

const claims = (uid) => ({ email: `${uid}@thapar.edu`, email_verified: true });
const db = (uid) => env.authenticatedContext(uid, claims(uid)).firestore();
const inHours = (h) => Timestamp.fromMillis(Date.now() + h * 3600 * 1000);

const view = (uid, hours = 25) => ({
  viewerId: uid,
  viewedAt: serverTimestamp(),
  expiresAt: inHours(hours),
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const fs = ctx.firestore();
    await setDoc(doc(fs, "stories", STORY), {
      id: STORY,
      userId: OWNER,
      storyImage: "",
      expiresAt: inHours(20),
    });
    await setDoc(doc(fs, "stories", STORY, "views", OTHER), {
      viewerId: OTHER,
      viewedAt: Timestamp.now(),
      expiresAt: inHours(25),
    });
  });
});

const viewRef = (fs, uid) => doc(fs, "stories", STORY, "views", uid);

test("a viewer can record their own view", async () => {
  await assertSucceeds(setDoc(viewRef(db(VIEWER), VIEWER), view(VIEWER)));
  // Watching again refreshes it.
  await assertSucceeds(setDoc(viewRef(db(VIEWER), VIEWER), view(VIEWER)));
});

test("nobody can record a view for someone else", async () => {
  await assertFails(setDoc(viewRef(db(VIEWER), OTHER), view(OTHER)));
  await assertFails(setDoc(viewRef(db(VIEWER), VIEWER), view(OTHER)));
});

test("a view must use the server time and a near expiry, nothing else", async () => {
  const fs = db(VIEWER);
  await assertFails(setDoc(viewRef(fs, VIEWER), { ...view(VIEWER), viewedAt: Timestamp.now() }));
  await assertFails(setDoc(viewRef(fs, VIEWER), view(VIEWER, 24 * 30)));
  await assertFails(setDoc(viewRef(fs, VIEWER), view(VIEWER, -1)));
  await assertFails(setDoc(viewRef(fs, VIEWER), { ...view(VIEWER), extra: true }));
});

test("the owner doesn't record views of their own story", async () => {
  await assertFails(setDoc(viewRef(db(OWNER), OWNER), view(OWNER)));
});

test("only the owner can list or count a story's views", async () => {
  const views = (fs) => collection(fs, "stories", STORY, "views");
  await assertSucceeds(getDocs(views(db(OWNER))));
  await assertSucceeds(getCountFromServer(views(db(OWNER))));
  await assertFails(getDocs(views(db(VIEWER))));
  await assertFails(getCountFromServer(views(db(VIEWER))));
  await assertFails(getDoc(viewRef(db(VIEWER), OTHER)));
});

test("a viewer can read and query only their own views", async () => {
  await assertSucceeds(getDoc(viewRef(db(OTHER), OTHER)));
  await assertSucceeds(
    getDocs(query(collectionGroup(db(OTHER), "views"), where("viewerId", "==", OTHER))),
  );
  await assertFails(
    getDocs(query(collectionGroup(db(VIEWER), "views"), where("viewerId", "==", OTHER))),
  );
  await assertFails(getDocs(collectionGroup(db(VIEWER), "views")));
});

test("the story itself carries no viewer list any more", async () => {
  await assertFails(
    updateDoc(doc(db(VIEWER), "stories", STORY), { viewedBy: [VIEWER], isViewed: true }),
  );
  await assertFails(
    updateDoc(doc(db(OWNER), "stories", STORY), { viewedBy: [OTHER] }),
  );
  const base = {
    userId: VIEWER,
    storyImage: "",
    expiresAt: inHours(24),
  };
  await assertSucceeds(setDoc(doc(db(VIEWER), "stories", "new1"), base));
  // Old app versions send an empty list; that's still accepted.
  await assertSucceeds(
    setDoc(doc(db(VIEWER), "stories", "new2"), { ...base, viewedBy: [], isViewed: false }),
  );
  await assertFails(
    setDoc(doc(db(VIEWER), "stories", "new3"), { ...base, viewedBy: [OTHER] }),
  );
});

test("the owner and the viewer can delete a view; others can't", async () => {
  await assertFails(deleteDoc(viewRef(db(VIEWER), OTHER)));
  await assertSucceeds(deleteDoc(viewRef(db(OTHER), OTHER)));
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(viewRef(ctx.firestore(), OTHER), { viewerId: OTHER, viewedAt: Timestamp.now(), expiresAt: inHours(1) }),
  );
  await assertSucceeds(deleteDoc(viewRef(db(OWNER), OTHER)));
});
