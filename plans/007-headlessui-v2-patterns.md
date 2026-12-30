---
status: done
source: idea.md
---

# Upgrade Headless UI to v2 stable patterns

**Status:** ✅ done

## Why

The old `Transition` + `as={Fragment}` pattern was more boilerplate than the v2 built-in transitions.

## Notes

`ConfirmModal.js`, `DeleteConfirmModal.js`, and `BackupRestoreModal.js` already use the clean v2 `Dialog`/`Dialog.Panel`/`Dialog.Title` API with no `Transition`/`Fragment` wrapper. `@headlessui/react` is pinned at `^2.2.9`.
