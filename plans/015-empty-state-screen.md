---
status: done
source: idea.md
---

# Empty state screen for record lists

**Status:** ✅ done

## Why

A plain "No records found" string is a dead end; a per-tab message plus icon is more helpful.

## Notes

`src/components/RecordList.js` renders a per-type empty message (`No {type} records yet.`) with supporting icon markup.
