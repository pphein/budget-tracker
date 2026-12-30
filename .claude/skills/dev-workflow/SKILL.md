---
name: dev-workflow
description: Run, build, and test this budget-tracker app (CRA + Capacitor). Use when asked to start the dev server, run tests, produce a production build, or sync/open the Android shell. Covers the storage-backend toggle and service-worker caching gotchas specific to this repo.
---

# Dev workflow — budget-tracker

This is a Create React App project (`react-scripts`), client-side only (no backend —
all data lives in `localStorage` or IndexedDB, chosen in Settings and routed through
`src/db.js`). Capacitor (`@capacitor/core`/`android`/`cli`) is installed as a
dependency but the `android/` native project has **not** been added yet — see the
`release` skill before trying to build an APK.

`start`/`build`/`test` run through **CRACO** (`craco.config.js`), not bare
`react-scripts` — added during the Tailwind v4 migration ([plan 006](../../../plans/006-tailwind-v4-upgrade.md))
because react-scripts 5.0.1 hardcodes its PostCSS plugin list and ignores
`postcss.config.js`, so it can't run the v4 `@tailwindcss/postcss` plugin
unejected. `craco.config.js` overrides the postcss-loader rule to inject it. Don't
revert these scripts back to plain `react-scripts` without re-checking that Tailwind
output still generates (`grep rounded-lg build/static/css/*.css` after a build —
if that's empty, utilities silently aren't being generated even though the build
"succeeds").

## Commands

| Task | Command | Notes |
|---|---|---|
| Dev server | `npm start` | Runs `craco start`. Serves on `http://localhost:3000`, hot reload. |
| Tests | `npm test` | Runs `craco test` (CRA/Jest interactive watch mode). Add `-- --watchAll=false` for a single non-interactive run (e.g. in CI or a one-shot check). |
| Production build | `npm run build` | Runs `craco build`, outputs to `build/`. This is also the only way to see real ESLint warnings — there is no separate `npm run lint` script; lint runs inline via CRA's `eslintConfig` in `package.json` during `start`/`build`. |
| Eject | `npm run eject` | Still plain `react-scripts eject` (craco doesn't require ejecting). One-way. Don't run this unless the user explicitly asks — it's a repo-wide irreversible change, not a dev task. |

## Things that will bite you in this repo specifically

- **Two storage backends.** `src/db.js` is a router between `src/storage/ls.js`
  (localStorage) and `src/storage/idb.js` (IndexedDB) based on a user Setting. If
  you're testing a data-layer change, check both — a bug in one backend won't show
  up testing the other. Default is localStorage.
- **Service worker caches aggressively.** This is a PWA (Workbox precaching). If
  changes don't show up in the browser during manual testing, hard-refresh or
  unregister the service worker in DevTools → Application → Service Workers, not
  just a normal reload.
- **Feature flags live in localStorage**, not a config file — keys like
  `featureRecurring`, `featureSplit`, `featureTemplates`, `featureBudgetLimits`,
  `featureCSVImport`, `featureQrImport` are plain `'true'`/`'false'` strings read
  in `App.js`. To exercise a flagged feature while testing, set the key directly
  in the browser console: `localStorage.setItem('featureRecurring', 'true')` then
  reload.
- **`App.js` is a ~1300-line single component** holding most app state as
  top-level `useState` (no Context/Redux — see `analysis.md` §2). When tracing
  how a prop reaches a component, start in `App.js`, not in a context provider.
- **i18n**: user-facing strings go in `src/i18n/strings.js`, keyed per-feature,
  with `en` and `my` (Burmese) dictionaries side by side. A key missing from one
  language falls back to the raw key at render time (see `LanguageContext.js`'s
  `t()`) — so a half-added string is silently visible as its own key, not an
  error. Always add new keys to both languages in the same edit.
