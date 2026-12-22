import { PBKDF2_ITERATIONS, bytesToBase64, base64ToBytes } from './cryptoCommon';

export const PIN_LENGTH        = 6;
export const MAX_FREE_ATTEMPTS = 5;

const SALT_KEY        = 'pinSalt';
const HASH_KEY        = 'pinHash';
const VERSION_KEY     = 'pinHashVersion'; // '2' = PBKDF2 (current); absent = legacy single-round SHA-256
const ENABLED_KEY     = 'pinEnabled';
const TIMEOUT_KEY     = 'lockTimeout';   // minutes; 0 = never
const LAST_ACTIVE_KEY = 'lastActive';
const KEYPAD_LAYOUT_KEY = 'keypadLayout'; // 'default' | 'randomized'
const FAIL_COUNT_KEY    = 'pinFailCount';
const LOCKOUT_UNTIL_KEY = 'pinLockoutUntil';

// Lockout durations (seconds) for the 5th, 6th, 7th, 8th, 9th+ failure
const LOCKOUT_DURATIONS_S = [30, 60, 120, 300, 900];

// ─── Brute-force helpers ──────────────────────────────────────────────────────
export const getFailCount = () =>
  parseInt(localStorage.getItem(FAIL_COUNT_KEY) || '0');

/** Returns remaining lockout in ms (0 = not locked). */
export const getLockoutRemaining = () =>
  Math.max(0, parseInt(localStorage.getItem(LOCKOUT_UNTIL_KEY) || '0') - Date.now());

// ─── Internal helpers ─────────────────────────────────────────────────────────
const generateSaltBytes = () => crypto.getRandomValues(new Uint8Array(16));

// Current (v2): PBKDF2-SHA256 at the same cost as the encryption KEK
// derivation in dataKey.js — a single fast SHA-256 round (v1, below) is
// brute-forceable offline in well under a second if the hash+salt leak.
const hashPinV2 = async (pin, saltBytes) => {
  const baseKey = await crypto.subtle.importKey('raw', new TextEncoder().encode(pin), 'PBKDF2', false, ['deriveBits']);
  const bits = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', salt: saltBytes, iterations: PBKDF2_ITERATIONS, hash: 'SHA-256' },
    baseKey,
    256
  );
  return bytesToBase64(new Uint8Array(bits));
};

// Legacy (v1): single-round SHA-256(pin + hex salt). Kept only so PINs set
// before the v2 upgrade still verify; a successful v1 match is immediately
// re-hashed to v2 (see verifyPin) so no PIN stays on the weaker scheme past
// its first unlock.
const hashPinV1Legacy = async (pin, saltHex) => {
  const data   = new TextEncoder().encode(pin + saltHex);
  const buffer = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(buffer)).map((b) => b.toString(16).padStart(2, '0')).join('');
};

// ─── Public API ───────────────────────────────────────────────────────────────
export const isPinEnabled = () => localStorage.getItem(ENABLED_KEY) === 'true';

export const setPin = async (pin) => {
  const saltBytes = generateSaltBytes();
  const hash = await hashPinV2(pin, saltBytes);
  localStorage.setItem(SALT_KEY, bytesToBase64(saltBytes));
  localStorage.setItem(HASH_KEY, hash);
  localStorage.setItem(VERSION_KEY, '2');
  localStorage.setItem(ENABLED_KEY, 'true');
};

/**
 * Returns { ok: true } on success, or
 * { ok: false, remainingMs: number } on failure/lockout.
 * remainingMs > 0 means the app is currently locked out.
 */
export const verifyPin = async (pin) => {
  // Refuse while locked out
  const remaining = getLockoutRemaining();
  if (remaining > 0) return { ok: false, remainingMs: remaining };

  const salt   = localStorage.getItem(SALT_KEY);
  const stored = localStorage.getItem(HASH_KEY);
  if (!salt || !stored) return { ok: false, remainingMs: 0 };

  const isLegacy = localStorage.getItem(VERSION_KEY) !== '2';
  const ok = isLegacy
    ? (await hashPinV1Legacy(pin, salt)) === stored
    : (await hashPinV2(pin, base64ToBytes(salt))) === stored;

  if (ok) {
    localStorage.removeItem(FAIL_COUNT_KEY);
    localStorage.removeItem(LOCKOUT_UNTIL_KEY);
    if (isLegacy) await setPin(pin); // transparently upgrade to the v2 KDF
    return { ok: true, remainingMs: 0 };
  }

  // Record failure and apply lockout if threshold reached
  const fails = getFailCount() + 1;
  localStorage.setItem(FAIL_COUNT_KEY, String(fails));

  if (fails >= MAX_FREE_ATTEMPTS) {
    const idx    = Math.min(fails - MAX_FREE_ATTEMPTS, LOCKOUT_DURATIONS_S.length - 1);
    const lockMs = LOCKOUT_DURATIONS_S[idx] * 1000;
    localStorage.setItem(LOCKOUT_UNTIL_KEY, String(Date.now() + lockMs));
    return { ok: false, remainingMs: lockMs };
  }

  return { ok: false, remainingMs: 0 };
};

export const disablePin = () => {
  localStorage.removeItem(SALT_KEY);
  localStorage.removeItem(HASH_KEY);
  localStorage.removeItem(VERSION_KEY);
  localStorage.removeItem(FAIL_COUNT_KEY);
  localStorage.removeItem(LOCKOUT_UNTIL_KEY);
  localStorage.setItem(ENABLED_KEY, 'false');
};

// ─── Auto-lock ────────────────────────────────────────────────────────────────
export const getLockTimeout  = () => parseInt(localStorage.getItem(TIMEOUT_KEY) ?? '5');
export const setLockTimeout  = (mins) => localStorage.setItem(TIMEOUT_KEY, String(mins));

// 'randomized' shuffles the PIN pad's digit positions on each mount, to
// resist shoulder-surfing; 'default' keeps the standard 1-9/0 layout.
export const getKeypadLayout = () => localStorage.getItem(KEYPAD_LAYOUT_KEY) || 'default';
export const setKeypadLayout = (layout) => localStorage.setItem(KEYPAD_LAYOUT_KEY, layout);
export const recordActivity  = () => localStorage.setItem(LAST_ACTIVE_KEY, String(Date.now()));

export const shouldLockNow = () => {
  if (!isPinEnabled()) return false;
  const mins = getLockTimeout();
  if (mins === 0) return false;
  const last = parseInt(localStorage.getItem(LAST_ACTIVE_KEY) || '0');
  return Date.now() - last > mins * 60 * 1000;
};
