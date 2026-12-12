// Boost rules: a boost must be a single batch with server timestamps, only
// for a complete profile, and at most once per 24 hours.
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
  deleteDoc,
  doc,
  getDoc,
  increment,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} from "firebase/firestore";

let env;
const UID = "alice";
const verified = { email: "alice@thapar.edu", email_verified: true };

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
    await setDoc(doc(ctx.firestore(), "users", UID), {
      uid: UID,
      username: "alice",
      isProfileComplete: true,
    });
  });
});

const db = (claims = verified, uid = UID) =>
  env.authenticatedContext(uid, claims).firestore();

function boostBatch(firestore, uid = UID) {
  const batch = writeBatch(firestore);
  batch.update(doc(firestore, "users", uid), { boostStartedAt: serverTimestamp() });
  batch.set(
    doc(firestore, "boosts", uid),
    { lastBoostAt: serverTimestamp(), totalBoosts: increment(1) },
    { merge: true },
  );
  return batch.commit();
}

async function seedBoost(hoursAgo, total = 1) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const at = Timestamp.fromMillis(Date.now() - hoursAgo * 3600 * 1000);
    await setDoc(doc(ctx.firestore(), "boosts", UID), { lastBoostAt: at, totalBoosts: total });
    await updateDoc(doc(ctx.firestore(), "users", UID), { boostStartedAt: at });
  });
}

test("first boost succeeds", async () => {
  await assertSucceeds(boostBatch(db()));
});

test("second boost within 24h is refused", async () => {
  await seedBoost(1);
  await assertFails(boostBatch(db()));
});

test("boost after 24h succeeds", async () => {
  await seedBoost(25);
  await assertSucceeds(boostBatch(db()));
});

test("incomplete profile can't boost", async () => {
  await env.withSecurityRulesDisabled((ctx) =>
    updateDoc(doc(ctx.firestore(), "users", UID), { isProfileComplete: false }));
  await assertFails(boostBatch(db()));
});

test("unverified email can't boost", async () => {
  await assertFails(boostBatch(db({ email: "alice@thapar.edu", email_verified: false })));
});

test("setting boostStartedAt without the cooldown record is refused", async () => {
  await assertFails(updateDoc(doc(db(), "users", UID), { boostStartedAt: serverTimestamp() }));
});

test("a made-up boost start time is refused", async () => {
  const future = Timestamp.fromMillis(Date.now() + 365 * 24 * 3600 * 1000);
  const firestore = db();
  const batch = writeBatch(firestore);
  batch.update(doc(firestore, "users", UID), { boostStartedAt: future });
  batch.set(doc(firestore, "boosts", UID), { lastBoostAt: future, totalBoosts: 1 });
  await assertFails(batch.commit());
});

test("resetting the cooldown record is refused", async () => {
  await seedBoost(1);
  await assertFails(deleteDoc(doc(db(), "boosts", UID)));
  await assertFails(setDoc(doc(db(), "boosts", UID), {
    lastBoostAt: Timestamp.fromMillis(0), totalBoosts: 1,
  }));
});

test("boosting someone else is refused", async () => {
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), "users", "bob"), { uid: "bob", isProfileComplete: true }));
  await assertFails(boostBatch(db(), "bob"));
});

test("only you can read your cooldown record", async () => {
  await seedBoost(1);
  await assertSucceeds(getDoc(doc(db(), "boosts", UID)));
  await assertFails(getDoc(doc(db({ email: "bob@thapar.edu", email_verified: true }, "bob"), "boosts", UID)));
});

test("normal profile edits still work while boosted", async () => {
  await seedBoost(0.1);
  await assertSucceeds(updateDoc(doc(db(), "users", UID), { bio: "hi" }));
});
