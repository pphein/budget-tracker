---
status: done
source: idea.md
---

# Replace native alert() in amount edit modal

**Status:** ✅ done

## Why

Native `alert()` breaks the app's modal styling and can't be dismissed consistently on mobile WebViews.

## Notes

`EditAmountModal.js` no longer exists in `src/components/` — it was superseded by `EditTransactionModal.js`, which uses the `InfoModal`/`Dialog` pattern instead of `alert()`.
