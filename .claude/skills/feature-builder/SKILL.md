---
name: feature-builder
description: Implement a feature or fix end-to-end from this repo's plans/ directory — read the plan, implement it following the codebase's existing conventions, verify it manually, and update the plan's status. Use when asked to work a specific plan item, or to pick up the next open plan.
---

# Feature builder — budget-tracker

Drives one `plans/NNN-*.md` item from `todo` to `done`. Use the `dev-workflow` skill
alongside this one for the actual run/build/test commands.

## Loop

1. **Pick the plan.** If the user named one, open it. Otherwise read `plans/README.md`
   and take the next item under "Open" (`todo` status).
2. **Read the plan file fully** — its Why and Notes sections carry the actual
   reasoning and any prior investigation; don't re-derive from scratch.
3. **Mark it `in-progress`** — flip the plan file's frontmatter `status` before
   starting, so the state is visible if the session is interrupted.
4. **Implement, following existing conventions** (see below) — don't introduce a
   new pattern (new state-management library, new modal library, new storage path)
   without flagging it to the user first; this codebase is deliberately
   minimal-dependency and prop-drilled.
5. **Verify manually.** Run `npm start`, exercise the actual feature in the browser
   per the plan's Why (not just a type-check) — this is a UI-heavy app where `npm
   run build` passing doesn't mean the feature works. If the feature is behind a
   `featureX` flag, enable it in `localStorage` first (see `dev-workflow` skill).
6. **Close the loop** — set the plan's `status` to `done` and add one line to its
   Notes section pointing at what changed (component name, or a short description
   — this repo doesn't need a commit hash, `git log` already has that).

## Conventions to follow (so new code matches the rest of the app)

- **State**: no Redux/Context. New top-level state goes as a `useState` in `App.js`
  and flows down as props, same as everything else there. Don't add a Context
  provider for a single new feature — that would be inconsistent with the rest of
  the app's (deliberate) prop-drilling style; see `analysis.md` §2 if asked why.
- **Storage**: never call `src/storage/ls.js` or `src/storage/idb.js` directly.
  Add new operations to `src/db.js`'s router so both backends stay in sync.
- **Modals**: use Headless UI's v2 `Dialog`/`Dialog.Panel`/`Dialog.Title` directly
  — no `Transition`/`as={Fragment}` wrapper (see `ConfirmModal.js` or
  `DeleteConfirmModal.js` as the reference pattern).
- **Dark mode**: every new visual component needs a `dark:` Tailwind variant
  alongside the light styling — this isn't optional polish, it's the existing
  convention across nearly every component.
- **i18n**: any new user-facing string goes in `src/i18n/strings.js` under both
  `en` and `my`, grouped under a `'feature.key'`-style namespace matching the
  existing entries — not inlined as a literal string in JSX.
- **Feature flags**: if the plan describes something optional/togglable, follow
  the existing flag pattern (`useState(() => localStorage.getItem('featureX') ===
  'true')`) rather than inventing a different config mechanism.
- **Formatting money/dates**: reuse the existing memoized helpers in `App.js`
  (`formatDate`, the `Intl.NumberFormat` singletons) rather than creating new
  ad-hoc formatters — this app already hit and fixed a perf bug from re-creating
  formatters per render (see `analysis.md` §4).

## When the plan itself turns out to be stale

Several `idea.md`-sourced plans were found already implemented when `plans/` was
created (2026-12-22) — the codebase had moved faster than the wishlist doc. If a
plan's Notes section doesn't match what you find in the code, trust the code,
update the plan's Notes to say what's actually true, and tell the user — don't
silently implement a duplicate of something that already exists.
