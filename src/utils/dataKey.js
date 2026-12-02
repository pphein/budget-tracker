/**
 * Data-encryption-key (DEK) lifecycle for envelope encryption of live
 * transaction data. A random DEK encrypts transaction fields; the DEK
 * itself is wrapped (AES-GCM) under a key derived from the user's PIN via
 * PBKDF2. Only the wrapped DEK is ever persisted — the raw DEK lives only
 * in memory for the page-load session, so changing the PIN re-wraps the
 * DEK instead of re-encrypting every record.
 *
 * Biometric unlock does not independently derive this key (WebAuthn gives
 * no portable way to do that yet) — it is only offered once the DEK is
 * already resident in memory from an earlier PIN unlock this session; see
 * PinScreen.js.
 */
import { PBKDF2_ITERATIONS, bytesToBase64, base64ToBytes, deriveKey } from './cryptoCommon';

const WRAPPED_DEK_KEY = 'encDekWrapped';
const SALT_BYTES = 16;
const IV_BYTES = 12;
const DEK_BYTES = 32;

let dek = null; // raw DEK bytes, in-memory only, for this page-load session

export const isEncryptionConfigured = () => localStorage.getItem(WRAPPED_DEK_KEY) != null;
export const isUnlocked = () => dek != null;

const wrapDek = async (dekBytes, pin) => {
  const saltBytes = crypto.getRandomValues(new Uint8Array(SALT_BYTES));
  const ivBytes = crypto.getRandomValues(new Uint8Array(IV_BYTES));
  const kek = await deriveKey(pin, saltBytes, PBKDF2_ITERATIONS, ['encrypt']);
  const wrapped = await crypto.subtle.encrypt({ name: 'AES-GCM', iv: ivBytes }, kek, dekBytes);
  localStorage.setItem(WRAPPED_DEK_KEY, JSON.stringify({
    salt: bytesToBase64(saltBytes),
    iv: bytesToBase64(ivBytes),
    wrappedDek: bytesToBase64(new Uint8Array(wrapped)),
    iterations: PBKDF2_ITERATIONS,
  }));
};

/** Generates a fresh DEK, wraps it under the given PIN, and holds it in memory. */
export const setupEncryption = async (pin) => {
  const dekBytes = crypto.getRandomValues(new Uint8Array(DEK_BYTES));
  await wrapDek(dekBytes, pin);
  dek = dekBytes;
};

/** Unwraps the stored DEK with the given PIN. Returns false on failure (wrong PIN or corrupted envelope). */
export const unlockEncryption = async (pin) => {
  const envelope = localStorage.getItem(WRAPPED_DEK_KEY);
  if (!envelope) return false;
  try {
    const { salt, iv, wrappedDek, iterations } = JSON.parse(envelope);
    const kek = await deriveKey(pin, base64ToBytes(salt), iterations, ['decrypt']);
    const plain = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: base64ToBytes(iv) }, kek, base64ToBytes(wrappedDek));
    dek = new Uint8Array(plain);
    return true;
  } catch {
    return false;
  }
};

/** Re-wraps the already-resident DEK under a new PIN. Data itself is untouched. */
export const rewrapEncryption = async (newPin) => {
  if (!dek) throw new Error('DEK not resident — cannot rewrap');
  await wrapDek(dek, newPin);
};

export const lockEncryption = () => {
  if (dek) dek.fill(0);
  dek = null;
};

const requireDek = () => {
  if (!dek) throw new Error('Data key is locked');
  return dek;
};

export const encryptPayload = async (obj) => {
  const ivBytes = crypto.getRandomValues(new Uint8Array(IV_BYTES));
  const key = await crypto.subtle.importKey('raw', requireDek(), 'AES-GCM', false, ['encrypt']);
  const plaintext = new TextEncoder().encode(JSON.stringify(obj));
  const cipherBuf = await crypto.subtle.encrypt({ name: 'AES-GCM', iv: ivBytes }, key, plaintext);
  return { iv: bytesToBase64(ivBytes), ciphertext: bytesToBase64(new Uint8Array(cipherBuf)) };
};

export const decryptPayload = async ({ iv, ciphertext }) => {
  const key = await crypto.subtle.importKey('raw', requireDek(), 'AES-GCM', false, ['decrypt']);
  const plainBuf = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: base64ToBytes(iv) }, key, base64ToBytes(ciphertext));
  return JSON.parse(new TextDecoder().decode(plainBuf));
};

/**
 * Decrypts every transaction back to plaintext and turns encryption off.
 * Must run while the DEK is still resident (i.e. before disablePin()/
 * disableBiometric() are called).
 */
export const disableEncryptionAndDecryptAll = async () => {
  if (!isEncryptionConfigured()) return;
  const { getTransactions, editTransaction } = await import('../db');
  const transactions = await getTransactions(); // decrypted, DEK still resident
  localStorage.removeItem(WRAPPED_DEK_KEY); // isEncryptionConfigured() now false
  await Promise.all(transactions.map((t) =>
    // Explicit enc:undefined clears the now-stale ciphertext blob — without
    // it the backend's merge-on-edit would leave an orphaned `enc` sitting
    // next to the restored plaintext fields, and later reads would try (and
    // fail) to decrypt it with a DEK that's about to be discarded.
    editTransaction(t.id, { ...t, enc: undefined })
  ));
  lockEncryption();
};
