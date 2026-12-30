---
status: done
source: idea.md
---

# Remove hardcoded 392-minute offset in date formatting

**Status:** ✅ done

## Why

`App.js` had `dateObj.setMinutes(dateObj.getMinutes() + 392)` as a timezone hack — fragile and wrong for users outside that specific offset.

## Notes

Current `formatDate` (src/App.js, ~line 527) formats directly via `new Date(isoString).toLocaleDateString(...)` with no manual minute offset. The hack is gone.
