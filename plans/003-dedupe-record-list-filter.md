---
status: done
source: idea.md
---

# Remove dead filter state from RecordList

**Status:** ✅ done

## Why

`RecordList` declared `tagFilter`/`startDate`/`endDate` state that nothing in the UI ever updated, and its dead filter logic read the wrong field (`record.datetime` instead of `record.date`). Filtering is owned by the parent (`App.js`).

## Notes

`grep` for `tagFilter`/`startDate`/`endDate`/`record.datetime` in `src/components/RecordList.js` returns nothing — the dead state was removed.
