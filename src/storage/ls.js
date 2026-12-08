/**
 * localStorage backend — works everywhere, no async setup needed.
 * Data keys: bt_tags, plus one bt_tx_<id> entry per transaction (see below).
 */
import { DEFAULT_TAGS } from './defaultTags';

const KEYS = { tags: 'bt_tags' };

const load = (key) => {
  try { return JSON.parse(localStorage.getItem(KEYS[key]) || '[]'); }
  catch { return []; }
};

const save = (key, data) => localStorage.setItem(KEYS[key], JSON.stringify(data));

const nextId = (items) =>
  items.length === 0 ? 1 : Math.max(...items.map((i) => i.id || 0)) + 1;

// ── Seed on first use ──────────────────────────────────────────────────────────
const ensureSeeded = () => {
  const tags = load('tags');
  if (tags.length === 0) {
    let id = 1;
    save('tags', DEFAULT_TAGS.map((t) => ({ ...t, id: id++ })));
  }
};

// ── Tags ───────────────────────────────────────────────────────────────────────
export const getTags = async () => {
  ensureSeeded();
  return load('tags');
};

export const addTag = async ({ name, type, colorIndex }) => {
  const tags = load('tags');
  save('tags', [...tags, { id: nextId(tags), name, type, colorIndex }]);
};

export const editTag = async (id, updates) => {
  save('tags', load('tags').map((t) =>
    t.id === id ? { ...t, ...updates } : t
  ));
};

export const deleteTag = async (id) => {
  save('tags', load('tags').filter((t) => t.id !== id));
};

export const clearTags = async () => save('tags', []);

export const syncDefaultTags = async () => {
  ensureSeeded();
  const tags        = load('tags');
  const names       = tags.map((t) => t.name.toLowerCase());
  const missing     = DEFAULT_TAGS.filter((t) => !names.includes(t.name.toLowerCase()));
  if (missing.length > 0) {
    let maxId = nextId(tags) - 1;
    save('tags', [...tags, ...missing.map((t) => ({ ...t, id: ++maxId }))]);
  }
  return load('tags');
};

// ── Transactions ─────────────────────────────────────────────────────────────
// Each transaction lives under its own `bt_tx_<id>` key, with `bt_tx_index`
// holding the ordered list of ids. This keeps add/edit/delete O(1) instead of
// rewriting the entire transaction history (as a single `bt_transactions`
// blob would) on every save — important once attachments/photos are involved.
const TX_INDEX_KEY   = 'bt_tx_index';
const TX_NEXT_ID_KEY = 'bt_tx_next_id';
const OLD_TX_KEY     = 'bt_transactions'; // pre-migration single-blob format
const txKey = (id) => `bt_tx_${id}`;

const loadTxIndex = () => {
  try { return JSON.parse(localStorage.getItem(TX_INDEX_KEY) || '[]'); }
  catch { return []; }
};
const saveTxIndex = (ids) => localStorage.setItem(TX_INDEX_KEY, JSON.stringify(ids));

const loadTx = (id) => {
  try { return JSON.parse(localStorage.getItem(txKey(id))); }
  catch { return null; }
};
const saveTxRecord = (id, record) => localStorage.setItem(txKey(id), JSON.stringify(record));
const removeTxRecord = (id) => localStorage.removeItem(txKey(id));

const nextTxId = () => {
  const next = parseInt(localStorage.getItem(TX_NEXT_ID_KEY) || '0', 10) + 1;
  localStorage.setItem(TX_NEXT_ID_KEY, String(next));
  return next;
};

// One-time migration from the old single-blob `bt_transactions` array into
// the per-key scheme above. Safe to call on every entry point — it's a no-op
// once `bt_tx_index` exists. Rolls back on failure (e.g. quota exceeded while
// writing the per-key copies) so the old blob stays intact and migration is
// retried next time rather than losing data.
const migrateTransactionsIfNeeded = () => {
  if (localStorage.getItem(TX_INDEX_KEY) !== null) return;
  const oldRaw = localStorage.getItem(OLD_TX_KEY);
  if (oldRaw === null) { saveTxIndex([]); return; }
  let oldTxs = [];
  try { oldTxs = JSON.parse(oldRaw) || []; } catch { oldTxs = []; }
  try {
    oldTxs.forEach((t) => saveTxRecord(t.id, t));
    const ids = oldTxs.map((t) => t.id);
    saveTxIndex(ids);
    localStorage.setItem(TX_NEXT_ID_KEY, String(ids.length ? Math.max(...ids) : 0));
    localStorage.removeItem(OLD_TX_KEY);
  } catch {
    oldTxs.forEach((t) => removeTxRecord(t.id));
    localStorage.removeItem(TX_INDEX_KEY);
  }
};

export const getTransactions = async () => {
  migrateTransactionsIfNeeded();
  return loadTxIndex().map(loadTx).filter(Boolean);
};

export const getTransaction = async (id) => {
  migrateTransactionsIfNeeded();
  return loadTx(id) || undefined;
};

// `record` is already fully built (fields normalized, optionally encrypted)
// by db.js — this backend just assigns an id and persists it. Returns the
// stored record (with id) so callers can update in-memory state without a
// full re-fetch.
export const addTransaction = async (record) => {
  migrateTransactionsIfNeeded();
  const id = nextTxId();
  const stored = { ...record, id };
  saveTxRecord(id, stored);
  saveTxIndex([...loadTxIndex(), id]);
  return stored;
};

export const editTransaction = async (id, updates) => {
  migrateTransactionsIfNeeded();
  const existing = loadTx(id);
  if (!existing) return undefined;
  const merged = { ...existing, ...updates, id };
  saveTxRecord(id, merged);
  return merged;
};

export const deleteTransaction = async (id) => {
  migrateTransactionsIfNeeded();
  removeTxRecord(id);
  saveTxIndex(loadTxIndex().filter((i) => i !== id));
};

export const clearTransactions = async () => {
  migrateTransactionsIfNeeded();
  loadTxIndex().forEach(removeTxRecord);
  saveTxIndex([]);
};
