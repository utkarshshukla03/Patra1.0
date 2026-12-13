// A tiny in-memory stand-in for the Admin Firestore API, covering only what
// account_cleanup.js and notifications.js use. Documents are kept by path.

class Snapshot {
  constructor(ref, data) {
    this.ref = ref;
    this.id = ref.id;
    this.exists = data !== undefined;
    this._data = data;
  }
  data() {
    return this._data === undefined ? undefined : { ...this._data };
  }
  get(field) {
    return this._data && this._data[field];
  }
}

class Ref {
  constructor(db, path) {
    this.db = db;
    this.path = path;
    this.id = path.split("/").pop();
  }
  collection(name) {
    return new Query(this.db, { parent: `${this.path}/${name}` });
  }
  async get() {
    return new Snapshot(this, this.db.docs.get(this.path));
  }
  async delete() {
    this.db.deleted.push(this.path);
    this.db.docs.delete(this.path);
  }
  async set(data, options = {}) {
    const old = options.merge ? this.db.docs.get(this.path) || {} : {};
    this.db.docs.set(this.path, { ...old, ...data });
  }
  async update(data) {
    this.db.updates.push({ path: this.path, data });
  }
}

class Query {
  constructor(db, { parent = null, group = null, filters = [], max = Infinity }) {
    Object.assign(this, { db, parent, group, filters, max });
  }
  doc(id) {
    return new Ref(this.db, `${this.parent}/${id}`);
  }
  where(field, op, value) {
    return new Query(this.db, { ...this, filters: [...this.filters, [field, op, value]] });
  }
  limit(n) {
    return new Query(this.db, { ...this, max: n });
  }
  _matches(path, data) {
    const parts = path.split("/");
    if (this.parent !== null) {
      if (parts.slice(0, -1).join("/") !== this.parent) return false;
    } else if (parts[parts.length - 2] !== this.group) {
      return false;
    }
    return this.filters.every(([field, op, value]) => {
      if (op === "==") return data[field] === value;
      if (op === "array-contains") return Array.isArray(data[field]) && data[field].includes(value);
      throw new Error(`fake: unsupported op ${op}`);
    });
  }
  async get() {
    const docs = [];
    for (const [path, data] of this.db.docs) {
      if (this._matches(path, data)) docs.push(new Snapshot(new Ref(this.db, path), data));
      if (docs.length >= this.max) break;
    }
    return { docs, empty: docs.length === 0, size: docs.length };
  }
}

class FakeFirestore {
  constructor(docs = {}) {
    this.docs = new Map(Object.entries(docs));
    this.deleted = [];
    this.updates = [];
  }
  collection(name) {
    return new Query(this, { parent: name });
  }
  collectionGroup(id) {
    return new Query(this, { group: id });
  }
  doc(path) {
    return new Ref(this, path);
  }
  async recursiveDelete(ref) {
    for (const path of [...this.docs.keys()]) {
      if (path === ref.path || path.startsWith(`${ref.path}/`)) {
        this.deleted.push(path);
        this.docs.delete(path);
      }
    }
  }
  has(path) {
    return this.docs.has(path);
  }
}

module.exports = { FakeFirestore };
