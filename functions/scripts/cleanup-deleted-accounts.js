#!/usr/bin/env node
/**
 * Runs the deleted-account cleanup by hand (for the Spark plan, or to retry
 * after the Cloud Function failed). See ../account_cleanup.js for what it
 * deletes.
 *
 * It handles every request the app left in account_deletions/{uid}, or the
 * accounts given with --uid (for ones deleted before the app wrote
 * requests, or from the Firebase console). Accounts that still exist are
 * skipped. It is a dry run unless you pass --apply.
 *
 * Usage (from the functions folder, after `npm install`):
 *   export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
 *   export CLOUDINARY_API_KEY=...  CLOUDINARY_API_SECRET=...
 *   node scripts/cleanup-deleted-accounts.js                 # dry run
 *   node scripts/cleanup-deleted-accounts.js --apply
 *   node scripts/cleanup-deleted-accounts.js --uid <uid> [--uid <uid>] [--apply]
 *
 * Without the Cloudinary key and secret, only Firestore is cleaned and the
 * requests are kept so photos can be deleted on a later run.
 */
const admin = require("firebase-admin");
const cleanup = require("../account_cleanup");

function parseArgs(argv) {
  const args = { apply: false, uids: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--apply") args.apply = true;
    else if (a === "--uid" && argv[i + 1]) args.uids.push(argv[++i]);
    else if (a === "--help" || a === "-h") args.help = true;
    else throw new Error(`Unknown argument: ${a}`);
  }
  return args;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log(require("fs").readFileSync(__filename, "utf8").split("*/")[0]);
    return;
  }

  admin.initializeApp();
  const db = admin.firestore();
  const cloudinary = cleanup.cloudinaryClient({
    apiKey: process.env.CLOUDINARY_API_KEY,
    apiSecret: process.env.CLOUDINARY_API_SECRET,
  });
  if (!cloudinary) {
    console.warn("No CLOUDINARY_API_KEY / CLOUDINARY_API_SECRET: photos will be left.\n");
  }

  const uids = args.uids.length
    ? args.uids
    : (await db.collection("account_deletions").get()).docs.map((d) => d.id);
  if (uids.length === 0) {
    console.log("No deleted accounts waiting for cleanup.");
    return;
  }

  const totals = { done: 0, partial: 0, skipped: 0 };
  for (const uid of uids) {
    const result = await cleanup.cleanupAccount({
      db,
      uid,
      userExists: (id) => cleanup.authUserExists(admin.auth(), id),
      cloudinary,
      dryRun: !args.apply,
    });
    totals[result.status]++;
  }
  console.log(
    `\n${uids.length} account(s): ${totals.done} ${args.apply ? "cleaned" : "would be cleaned"}, ` +
      `${totals.partial} incomplete, ${totals.skipped} skipped (still exist).` +
      (args.apply ? "" : "\nDry run: nothing was deleted. Add --apply to delete."),
  );
  if (totals.partial) process.exitCode = 1;
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
