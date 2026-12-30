# Plans

Tracked initiatives for this repo, one file per item. Originally seeded from `idea.md`
and checked against the current codebase on 2026-12-22 — most of `idea.md` turned out
to already be implemented, so statuses below reflect reality, not the original wishlist.

Status values: `todo`, `in-progress`, `done`.

When you start work on a `todo` item, flip its frontmatter `status` to `in-progress`.
When it ships, flip it to `done` and add a line to its Notes section pointing at the
evidence (file/line, or the commit). See the `feature-builder` skill for the full loop.

## Open

_None._

## Done

| Plan | Status |
|---|---|
| [001 — Replace native alert() in amount edit modal](001-fix-edit-amount-alert.md) | ✅ done |
| [002 — Remove hardcoded 392-minute offset in date formatting](002-fix-datetime-offset.md) | ✅ done |
| [003 — Remove dead filter state from RecordList](003-dedupe-record-list-filter.md) | ✅ done |
| [004 — Sort balance view rows by date](004-balance-date-sorting.md) | ✅ done |
| [005 — Delete unused legacy files](005-delete-unused-legacy-files.md) | ✅ done |
| [006 — Upgrade Tailwind CSS v3 to v4](006-tailwind-v4-upgrade.md) | ✅ done |
| [007 — Upgrade Headless UI to v2 stable patterns](007-headlessui-v2-patterns.md) | ✅ done |
| [008 — Replace xlsx with a lighter alternative](008-replace-xlsx.md) | ✅ done |
| [009 — Extract InfoModal into its own component file](009-extract-infomodal.md) | ✅ done |
| [010 — Mobile bottom navigation bar](010-mobile-bottom-nav.md) | ✅ done |
| [011 — Summary cards at the top of each tab](011-summary-cards.md) | ✅ done |
| [012 — Tag chips with color badges](012-tag-chips-color-badges.md) | ✅ done |
| [013 — Full transaction edit modal](013-full-transaction-edit-modal.md) | ✅ done |
| [014 — Delete confirmation dialog](014-delete-confirmation-dialog.md) | ✅ done |
| [015 — Empty state screen](015-empty-state-screen.md) | ✅ done |
| [016 — Toast notifications](016-toast-notifications.md) | ✅ done |
| [017 — Record list sortable columns + running total](017-sortable-columns-running-total.md) | ✅ done |
| [018 — Balance tab chart + summary](018-balance-tab-chart-summary.md) | ✅ done |
| [019 — Dark mode](019-dark-mode.md) | ✅ done |
| [020 — Skeleton loading state](020-skeleton-loading-state.md) | ✅ done |
| [021 — Dedicated tags management page](021-tags-management-page.md) | ✅ done |
| [022 — Randomized PIN keypad layout option](022-randomized-keypad-layout.md) | ✅ done |
| [023 — Flutter/web UI/UX + feature parity](023-flutter-web-parity.md) | ✅ done |

## Adding a new plan

Create `plans/NNN-short-slug.md` with:

```markdown
---
status: todo
source: <where this idea came from, or omit>
---

# Title

**Status:** 🔲 todo

## Why

Why this matters — the problem or motivation.

## Notes

Implementation notes, evidence of current state, or next steps.
```
