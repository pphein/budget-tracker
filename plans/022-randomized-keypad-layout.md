---
status: done
---

# Add randomized PIN keypad layout option

**Status:** ✅ done

## Why

The PIN pad (`PinPad.js`) always rendered digits in the fixed 1-9/0 order. A
"Randomized" option shuffles digit positions each time the pad mounts, so
someone watching over your shoulder can't learn your PIN from finger
positions alone — the on-screen location of each digit changes every time.

## Notes

- `src/utils/pin.js` — added `getKeypadLayout`/`setKeypadLayout`, persisted
  under the `keypadLayout` localStorage key (`'default'` | `'randomized'`).
- `src/components/PinPad.js` — shuffles the 10 digits via Fisher-Yates
  once per mount (`useMemo`, empty deps) when the setting is `'randomized'`;
  blank and backspace stay in their fixed corner slots. Re-shuffling is
  per-mount (each time the PIN screen/modal opens), not per keystroke.
- `src/components/SettingsModal.js` — new "Keypad Layout" segmented control
  in the Security section (visible only when PIN lock is enabled), next to
  Auto-lock, following the same `LOCK_OPTIONS`/`STORAGE_OPTIONS` pattern
  already in the file.
- `src/i18n/strings.js` — added `settings.keypadLayout` and hint strings in
  both `en` and `my`.
- Hardware keyboard entry (physical digit keys) is unaffected — `PinScreen.js`
  maps the literal key value, not screen position, so randomization only
  changes what's shown on the on-screen pad.
- Verified: `npm run build` compiles clean with no new warnings.
