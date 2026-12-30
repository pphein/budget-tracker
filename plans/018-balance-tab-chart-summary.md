---
status: done
source: idea.md
---

# Balance tab — chart + summary

**Status:** ✅ done

## Why

A chart above the balance table (plus pinned totals) gives an at-a-glance trend view instead of only raw numbers.

## Notes

`src/components/BalanceChart.js` exists (Recharts `ComposedChart`), and `src/App.js` computes `balanceTotals` via `useMemo` for the pinned summary row.
