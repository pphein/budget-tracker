/**
 * Shared low-level crypto helpers — PBKDF2 key derivation and base64
 * encoding — used by backup.js (password-based backup encryption) and
 * dataKey.js (PIN-derived envelope encryption of live data).
 */

export const PBKDF2_ITERATIONS = 250000;

// ─── base64 helpers (chunked — avoids call-stack overflow on large payloads,
// e.g. transactions carrying base64 photo attachments) ─────────────────────
const CHUNK = 0x8000;

export const bytesToBase64 = (bytes) => {
  let binary = '';
  for (let i = 0; i < bytes.length; i += CHUNK) {
    binary += String.fromCharCode(...bytes.subarray(i, i + CHUNK));
  }
  return btoa(binary);
};

export const base64ToBytes = (b64) => {
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
};

// ─── PBKDF2 → AES-GCM key derivation ───────────────────────────────────────
export const deriveKey = async (password, saltBytes, iterations, usages) => {
  const baseKey = await crypto.subtle.importKey(
    'raw', new TextEncoder().encode(password), 'PBKDF2', false, ['deriveKey']
  );
  return crypto.subtle.deriveKey(
    { name: 'PBKDF2', salt: saltBytes, iterations, hash: 'SHA-256' },
    baseKey,
    { name: 'AES-GCM', length: 256 },
    false,
    usages
  );
};
