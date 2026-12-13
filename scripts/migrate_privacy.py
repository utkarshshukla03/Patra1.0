#!/usr/bin/env python3
"""One-off privacy migration for existing Patra data (Firebase Admin SDK).

What it does:
  1. users/{uid}: moves `email` and `dateOfBirth` into users/{uid}/private/details
     and removes them from the public profile. Recomputes `age`.
  2. usernames/{name}: backfills username reservations ({uid}).
  3. matches, match_notifications, likes, super_likes, like_requests:
     strips copied private fields (email, location, interests, full profiles)
     from the embedded user snapshots.
  4. stories: removes raw "Lat: .., Lng: .." location names and rounds stored
     coordinates to 3 decimals (~100 m).
  5. users/{uid}: sets isProfileComplete = true on existing profiles that have
     a username and at least one real photo. The discovery feed and the login
     gate only accept profiles with this flag; the old signup flow often left
     it false or missing, which hid those people from everyone's feed.
     Profiles that are still incomplete are listed with what they lack.
  6. users/{uid}: removes the old client-set boost fields (isBoostActive,
     boostStartTime, boostExpiryTime). Boosts now use `boostStartedAt`,
     which firestore.rules only accept as part of a valid boost.
  7. stories: moves each story's `viewedBy` list (readable by everyone) into
     owner-only stories/{id}/views/{viewerUid} documents, then removes
     `viewedBy` and `isViewed` from the story. Run it after deploying the
     new firestore.rules and indexes.

It is a dry run by default and only prints what it would change.

Usage:
  pip install firebase-admin
  export GOOGLE_APPLICATION_CREDENTIALS=/path/to/NEW-rotated-service-account.json
  python3 scripts/migrate_privacy.py            # dry run
  python3 scripts/migrate_privacy.py --apply    # write changes

  # Only step 5 (profile completion), dry run then for real:
  python3 scripts/migrate_privacy.py --only profile-completion
  python3 scripts/migrate_privacy.py --only profile-completion --apply

  # Only step 6 (old boost fields):
  python3 scripts/migrate_privacy.py --only legacy-boosts

  # Only step 7 (story views):
  python3 scripts/migrate_privacy.py --only story-views
"""

import argparse
from datetime import date, datetime, timedelta, timezone

import firebase_admin
from firebase_admin import firestore

PRIVATE_SNAPSHOT_KEYS = {"email", "location", "interests", "photoUrls", "orientation", "gender"}
SNAPSHOT_FIELDS = {
    "matches": ["user1Data", "user2Data"],
    "match_notifications": ["fromUserData", "toUserData"],
    "likes": ["fromUserData"],
    "super_likes": ["fromUserData"],
    "like_requests": ["fromUserData", "fullUserData"],
}


def age_from(dob):
    if dob is None:
        return None
    if isinstance(dob, datetime):
        dob = dob.date()
    if not isinstance(dob, date):
        return None
    today = date.today()
    return today.year - dob.year - ((today.month, today.day) < (dob.month, dob.day))


class Writer:
    def __init__(self, db, apply):
        self.db, self.apply, self.batch, self.count, self.total = db, apply, db.batch(), 0, 0

    def _op(self, describe, fn):
        self.total += 1
        print(("WRITE " if self.apply else "DRY   ") + describe)
        if not self.apply:
            return
        fn(self.batch)
        self.count += 1
        if self.count >= 400:
            self.flush()

    def set(self, ref, data, merge=False):
        self._op(f"set {ref.path} {sorted(data)}", lambda b: b.set(ref, data, merge=merge))

    def update(self, ref, data):
        self._op(f"update {ref.path} {sorted(data)}", lambda b: b.update(ref, data))

    def flush(self):
        if self.apply and self.count:
            self.batch.commit()
            self.batch, self.count = self.db.batch(), 0


def migrate_users(db, w):
    reserved = {doc.id: doc.to_dict().get("uid") for doc in db.collection("usernames").stream()}
    for doc in db.collection("users").stream():
        data = doc.to_dict() or {}
        public_update, private_update = {}, {}

        if "email" in data:
            private_update["email"] = (data.get("email") or "").strip().lower()
            public_update["email"] = firestore.DELETE_FIELD
        if "dateOfBirth" in data:
            private_update["dateOfBirth"] = data.get("dateOfBirth")
            public_update["dateOfBirth"] = firestore.DELETE_FIELD
            age = age_from(data.get("dateOfBirth"))
            if age is not None and age != data.get("age"):
                public_update["age"] = age
        if data.get("uid") != doc.id:
            public_update["uid"] = doc.id

        if private_update:
            w.set(doc.reference.collection("private").document("details"), private_update, merge=True)
        if public_update:
            w.update(doc.reference, public_update)

        username = (data.get("username") or "").strip().lower()
        if username and username not in reserved:
            reserved[username] = doc.id
            w.set(db.collection("usernames").document(username),
                  {"uid": doc.id, "createdAt": firestore.SERVER_TIMESTAMP})
        elif username and reserved.get(username) != doc.id:
            print(f"WARN  duplicate username '{username}': {doc.id} (reserved by {reserved[username]})")


def scrub_snapshot(snapshot):
    if not isinstance(snapshot, dict):
        return None
    cleaned = {
        "name": snapshot.get("name") or snapshot.get("username") or "Unknown",
        "photo": snapshot.get("photo") or snapshot.get("photoUrl") or "",
        "age": snapshot.get("age"),
        "bio": snapshot.get("bio") or "",
    }
    if "via.placeholder.com" in cleaned["photo"]:
        cleaned["photo"] = ""
    return None if cleaned == snapshot else cleaned


def migrate_snapshots(db, w):
    for collection, fields in SNAPSHOT_FIELDS.items():
        for doc in db.collection(collection).stream():
            data = doc.to_dict() or {}
            update = {}
            for field in fields:
                if field in data and (set(data[field] or {}) & PRIVATE_SNAPSHOT_KEYS
                                      or "username" in (data[field] or {})):
                    cleaned = scrub_snapshot(data[field])
                    if cleaned is not None:
                        update[field] = cleaned
            if update:
                w.update(doc.reference, update)


def migrate_stories(db, w):
    for doc in db.collection("stories").stream():
        location = (doc.to_dict() or {}).get("location") or {}
        update = {}
        name = location.get("locationName") or ""
        if name.startswith("Lat:"):
            update["location.locationName"] = "Nearby"
        for key in ("latitude", "longitude"):
            value = location.get(key)
            if isinstance(value, (int, float)) and round(value, 3) != value:
                update[f"location.{key}"] = round(value, 3)
        if update:
            w.update(doc.reference, update)


def real_photos(data):
    photos = list(data.get("photoUrls") or [])
    if data.get("photoUrl"):
        photos.append(data["photoUrl"])
    return [p for p in photos
            if isinstance(p, str) and p.strip() and "via.placeholder.com" not in p]


def migrate_profile_completion(db, w):
    already = fixed = incomplete = 0
    for doc in db.collection("users").stream():
        data = doc.to_dict() or {}
        if data.get("isProfileComplete") is True:
            already += 1
            continue

        missing = []
        if not (data.get("username") or "").strip():
            missing.append("username")
        if not real_photos(data):
            missing.append("photo")

        if missing:
            incomplete += 1
            print(f"SKIP  users/{doc.id} ({data.get('username') or data.get('name') or 'no name'}): "
                  f"still incomplete, missing {', '.join(missing)}")
            continue

        fixed += 1
        w.update(doc.reference, {"isProfileComplete": True})

    print(f"\nprofile completion: {already} already complete, {fixed} to mark complete, "
          f"{incomplete} left incomplete")


LEGACY_BOOST_FIELDS = ("isBoostActive", "boostStartTime", "boostExpiryTime")


def migrate_legacy_boosts(db, w):
    for doc in db.collection("users").stream():
        data = doc.to_dict() or {}
        present = [f for f in LEGACY_BOOST_FIELDS if f in data]
        if present:
            w.update(doc.reference, {f: firestore.DELETE_FIELD for f in present})


# Keep in sync with StoryService.viewLifetime.
VIEW_LIFETIME = timedelta(hours=25)


def migrate_story_views(db, w):
    now = datetime.now(timezone.utc)
    for doc in db.collection("stories").stream():
        data = doc.to_dict() or {}
        if "viewedBy" not in data and "isViewed" not in data:
            continue
        owner = data.get("userId")
        expires = data.get("expiresAt")
        # Expired stories are never shown again; just drop their lists.
        if isinstance(expires, datetime) and expires > now:
            for viewer in set(data.get("viewedBy") or []):
                if not isinstance(viewer, str) or not viewer or viewer == owner:
                    continue
                w.set(doc.reference.collection("views").document(viewer), {
                    "viewerId": viewer,
                    "viewedAt": firestore.SERVER_TIMESTAMP,
                    "expiresAt": now + VIEW_LIFETIME,
                })
        w.update(doc.reference, {
            "viewedBy": firestore.DELETE_FIELD,
            "isViewed": firestore.DELETE_FIELD,
        })


STEPS = {
    "users": migrate_users,
    "snapshots": migrate_snapshots,
    "stories": migrate_stories,
    "profile-completion": migrate_profile_completion,
    "legacy-boosts": migrate_legacy_boosts,
    "story-views": migrate_story_views,
}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--apply", action="store_true", help="write changes (default: dry run)")
    parser.add_argument("--only", choices=sorted(STEPS), action="append",
                        help="run only this step (repeatable; default: all steps)")
    args = parser.parse_args()

    firebase_admin.initialize_app()
    db = firestore.client()
    w = Writer(db, args.apply)

    for name in args.only or STEPS:
        STEPS[name](db, w)
    w.flush()

    print(f"\n{w.total} change(s) {'written' if args.apply else 'planned (dry run)'}.")


if __name__ == "__main__":
    main()
