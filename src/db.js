/**
 * Storage router — delegates to the backend chosen in Settings.
 * Default: 'localStorage' (works everywhere, no async setup).
 * Alternative: 'indexedDB' (persists across origins, larger capacity).
 */
import * as ls  from './storage/ls';
import * as idb from './storage/idb';
import { isEncryptionConfigured, encryptPayload, decryptPayload } from './utils/dataKey';

// Fields kept plaintext so the storage backend can still filter/sort on them
// (see src/utils/dataKey.js for the key model). Everything else about a
// transaction is sensitive and goes into the encrypted `enc` blob.
const PLAINTEXT_FIELDS  = ['id', 'date', 'type', 'accountId', 'toAccountId', 'deletedAt', 'cleared'];
const SENSITIVE_FIELDS  = ['amount', 'origAmount', 'notes', 'tag', 'attachment', 'currency', 'fxRate'];

const splitForEncryption = (record) => {
  const plain = {};
  const sensitive = {};
  Object.entries(record).forEach(([key, value]) => {
    if (PLAINTEXT_FIELDS.includes(key)) plain[key] = value;
    else sensitive[key] = value;
  });
  return { plain, sensitive };
};

const encryptTransaction = async (record) => {
  if (!isEncryptionConfigured()) return record;
  const { plain, sensitive } = splitForEncryption(record);
  // Explicitly clear any stale top-level sensitive fields left over from a
  // record that was previously stored in plaintext (relevant on re-encrypt
  // during PIN setup, and on any edit of a legacy unmigrated record).
  const cleared = {};
  SENSITIVE_FIELDS.forEach((f) => { cleared[f] = undefined; });
  return { ...cleared, ...plain, enc: await encryptPayload(sensitive) };
};

const decryptTransaction = async (record) => {
  if (!record.enc) return record;
  const { enc, ...plain } = record;
  const sensitive = await decryptPayload(enc);
  return { ...plain, ...sensitive };
};

const buildTransactionRecord = ({ type, tag, amount, date, notes, currency, origAmount, attachment, deletedAt, accountId, toAccountId, cleared, fxRate }) => {
  const record = { type, tag, amount: parseFloat(amount), date, notes: notes || '' };
  if (currency)           record.currency    = currency;
  if (origAmount != null) record.origAmount  = origAmount;
  if (fxRate != null)     record.fxRate      = fxRate;
  if (attachment)         record.attachment  = attachment;
  if (deletedAt)          record.deletedAt   = deletedAt;
  if (accountId)          record.accountId   = accountId;
  if (toAccountId)        record.toAccountId = toAccountId;
  if (cleared)            record.cleared     = true;
  return record;
};

export const STORAGE_KEY     = 'storageType';
export const STORAGE_OPTIONS = [
  { value: 'localStorage', label: 'Local Storage' },
  { value: 'indexedDB',    label: 'IndexedDB'     },
];

export const getStorageType = () =>
  localStorage.getItem(STORAGE_KEY) || 'localStorage';

export const setStorageType = (type) =>
  localStorage.setItem(STORAGE_KEY, type);

const store = () => getStorageType() === 'indexedDB' ? idb : ls;

// ── Tags ───────────────────────────────────────────────────────────────────────
export const getTags          = (...a) => store().getTags(...a);
export const addTag           = (...a) => store().addTag(...a);
export const editTag          = (...a) => store().editTag(...a);
export const deleteTag        = (...a) => store().deleteTag(...a);
export const syncDefaultTags  = (...a) => store().syncDefaultTags(...a);
export const clearTags        = (...a) => store().clearTags(...a);

// ── Transactions ───────────────────────────────────────────────────────────────
export const getTransactions = async () => {
  const raw = await store().getTransactions();
  return Promise.all(raw.map(decryptTransaction));
};

// Both return the fully decrypted, plain record (with id) so callers can
// patch their in-memory transaction list directly instead of re-fetching
// and re-decrypting the entire history after every single save.
export const addTransaction = async (input) => {
  const record = buildTransactionRecord(input);
  const toStore = await encryptTransaction(record);
  const saved = await store().addTransaction(toStore);
  return decryptTransaction(saved);
};

export const editTransaction = async (id, updates) => {
  if (!isEncryptionConfigured()) return store().editTransaction(id, updates);
  const existingRaw = await store().getTransaction(id);
  if (!existingRaw) throw new Error(`Transaction ${id} not found`);
  const existing = await decryptTransaction(existingRaw);
  const merged = { ...existing, ...updates, id };
  const toStore = await encryptTransaction(merged);
  await store().editTransaction(id, toStore);
  return merged;
};

export const deleteTransaction = (...a) => store().deleteTransaction(...a);
export const clearTransactions = (...a) => store().clearTransactions(...a);
