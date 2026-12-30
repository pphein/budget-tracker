---
status: done
source: idea.md
---

# Record list — sortable columns + running total

**Status:** ✅ done

## Why

Sorting by column and a running balance column make the raw transaction table more useful without leaving the page.

## Notes

`src/components/RecordList.js` has `sortKey`/`sortDir` state, a `SortIcon` component, a memoized `sorted` array, and a "Running" total column.
