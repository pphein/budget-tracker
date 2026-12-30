---
status: done
source: idea.md
---

# Upgrade Tailwind CSS v3 to v4

**Status:** ✅ done

## Why

v4 drops `tailwind.config.js` in favor of CSS-based config, and gives a faster build with smaller output via native CSS cascade layers.

## Notes

- Ran the official `npx @tailwindcss/upgrade` codemod, which renamed utility classes
  across all ~68 `src/` files (`shadow-sm`→`shadow-xs`, bare `rounded`→`rounded-sm`,
  `flex-shrink-0`→`shrink-0`, `[var(--x)]`→`(--x)`, etc.), deleted `tailwind.config.js`,
  and rewrote `postcss.config.js`/`src/index.css` for v4 (`@import 'tailwindcss'`,
  `@custom-variant dark (&:is(.dark *));` to preserve the existing class-based dark
  mode toggle, `@theme` for the `slide-up` keyframes).
- Fixed one regression the codemod missed: `InfoModal.js` used `bg-opacity-40`,
  which v4 dropped entirely (opacity utilities were removed in favor of the
  `/opacity` modifier) — silently generated zero CSS, so the modal backdrop would've
  rendered fully opaque. Changed to `bg-black/40`.
- **Blocker found by actually running the app** (not just `npm run build` passing):
  `react-scripts@5.0.1` hardcodes its PostCSS plugin list in
  `node_modules/react-scripts/config/webpack.config.js` and ignores
  `postcss.config.js` (`postcssOptions.config: false`). It only adds Tailwind to that
  hardcoded list if `tailwind.config.js` exists (gone post-migration), and even then
  uses the old v3 plugin name `'tailwindcss'`, not v4's `@tailwindcss/postcss`. Net
  effect: zero Tailwind utilities were generated in dev or prod build — only the
  theme/reset layer — despite a clean-looking build log.
- Fixed by adding `@craco/craco` (new devDependency) + `craco.config.js`, which
  overrides the postcss-loader rule to use `@tailwindcss/postcss` +
  `postcss-flexbugs-fixes` (v4 handles vendor prefixing itself, so
  `postcss-preset-env`/`autoprefixer` are no longer needed). `package.json` scripts
  (`start`/`build`/`test`) now call `craco` instead of `react-scripts` directly;
  `eject` is unchanged (still `react-scripts eject`, since craco doesn't need
  ejecting).
- Added an explicit `@source './**/*.{js,jsx}';` in `src/index.css` — belt-and-suspenders
  alongside the craco fix, since Tailwind v4's automatic content detection is
  sensitive to the `from`/cwd context a bundler passes into PostCSS.
- Verified visually with a headless Chrome screenshot (light + dark + Settings modal)
  after the craco fix — rounded corners, shadows, colors, and the dark-mode class
  toggle all render correctly. `npm run build` output confirms real utility CSS now
  ships (`.rounded-lg{border-radius:var(--radius-lg)}` etc. present; gzip size grew
  ~5KB from the previously-empty utilities layer).
- One pre-existing, unrelated test failure: `App.test.js` throws on
  `window.matchMedia is not a function` (jsdom doesn't mock it) — confirmed present
  before this migration too (`src/App.js`'s `getInitialTheme`), not something this
  upgrade introduced or something this plan's scope covers.
