// account_deletions/{uid}: the app's request for server cleanup. Only the
// account itself can write it, and only with its own current photo URLs.
// Run: cd firestore-tests && npm install && npm test   (needs Java)
import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import { deleteDoc, doc, getDoc, serverTimestamp, setDoc } from "firebase/firestore";

let env;
const ME = "mira";
const OTHER = "omar";
const MY_PHOTOS = ["https://res.cloudinary.com/dugh2jryo/image/upload/v1/patra_dating_app/profile_images/m1.jpg"];
const HER_PHOTO = "https://res.cloudinary.com/dugh2jryo/image/upload/v1/patra_dating_app/profile_images/o1.jpg";

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-patra",
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const fs = ctx.firestore();
    await setDoc(doc(fs, "users", ME), { uid: ME, photoUrls: MY_PHOTOS, photoUrl: "" });
    await setDoc(doc(fs, "users", OTHER), { uid: OTHER, photoUrls: [HER_PHOTO] });
  });
});

const db = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@thapar.edu`, email_verified: true }).firestore();

const request = (photoUrls = MY_PHOTOS, extra = {}) => ({
  uid: ME,
  photoUrls,
  photoUrl: "",
  requestedAt: serverTimestamp(),
  ...extra,
});

test("you can ask for your own cleanup, with your own photos", async () => {
  await assertSucceeds(setDoc(doc(db(ME), "account_deletions", ME), request()));
  // Again, if the first try didn't finish.
  await assertSucceeds(setDoc(doc(db(ME), "account_deletions", ME), request()));
});

test("you can't add someone else's photos", async () => {
  await assertFails(
    setDoc(doc(db(ME), "account_deletions", ME), request([...MY_PHOTOS, HER_PHOTO])),
  );
  await assertFails(setDoc(doc(db(ME), "account_deletions", ME), request([HER_PHOTO])));
});

test("you can't ask for someone else's cleanup", async () => {
  await assertFails(
    setDoc(doc(db(ME), "account_deletions", OTHER), { ...request([HER_PHOTO]), uid: OTHER }),
  );
});

test("no extra fields, and the time is the server's", async () => {
  await assertFails(setDoc(doc(db(ME), "account_deletions", ME), request(MY_PHOTOS, { status: "done" })));
  await assertFails(
    setDoc(doc(db(ME), "account_deletions", ME), request(MY_PHOTOS, { requestedAt: new Date() })),
  );
});

test("clients can't read or remove requests", async () => {
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), "account_deletions", ME), { uid: ME, photoUrls: MY_PHOTOS }),
  );
  await assertFails(getDoc(doc(db(ME), "account_deletions", ME)));
  await assertFails(deleteDoc(doc(db(ME), "account_deletions", ME)));
});

test("a profile without photos sends empty values", async () => {
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), "users", ME), { uid: ME }),
  );
  await assertSucceeds(setDoc(doc(db(ME), "account_deletions", ME), request([])));
});
