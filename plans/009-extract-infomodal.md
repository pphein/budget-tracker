---
status: done
source: idea.md
---

# Extract InfoModal into its own component file

**Status:** ✅ done

## Why

`InfoModal` was inline in `App.js`; pulling it out lets other components (like the amount/transaction edit modal) reuse it.

## Notes

`src/components/InfoModal.js` exists and is imported by `App.js` (`import InfoModal from './components/InfoModal'`).
