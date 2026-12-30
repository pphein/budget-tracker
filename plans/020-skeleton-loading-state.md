---
status: done
source: idea.md
---

# Skeleton loading state while IndexedDB loads

**Status:** ✅ done

## Why

The list previously just appeared empty then popped in once data resolved, which read as a glitch rather than a load.

## Notes

`src/components/SkeletonRows.js` exists for the shimmer placeholder rows.
