---
status: done
source: idea.md
---

# Sort balance view rows by date

**Status:** ✅ done

## Why

The balance table grouped transactions with `Object.values(reduce(...))` but never sorted the result, so rows could appear out of date order.

## Notes

`src/App.js` `balanceData` (~line 854) ends with `.sort((a, b) => a.date.localeCompare(b.date))`. Already sorted.
