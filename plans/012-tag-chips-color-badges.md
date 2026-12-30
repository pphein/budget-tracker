---
status: done
source: idea.md
---

# Tag chips with color badges

**Status:** ✅ done

## Why

Colored chip badges read faster than a plain-text tag dropdown, and auto-assigning color on creation removes a manual step.

## Notes

`src/storage/defaultTags.js` stores a `colorIndex` per tag, `src/utils/tagColors.js` maps it to Tailwind classes, and `src/components/TagSelect.js` renders colored dot + pill chips in both the selector and the list.
