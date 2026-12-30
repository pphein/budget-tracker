---
status: done
source: idea.md
---

# Delete unused legacy files

**Status:** ✅ done

## Why

`BudgetTracker.js`, `IncomeExpenseTabs.js`, `TagInput.js`, and `src/storage.js` were dead code left over from before the IndexedDB/db-router rewrite.

## Notes

None of these files exist in the current tree. Storage now goes through `src/db.js` → `src/storage/{ls,idb}.js`.
