---
name: release
description: Cut a release of this budget-tracker app — version bump, production web build, Vercel web deploy, and packaging the Capacitor Android shell. Use when asked to release, ship, deploy, or build an APK/AAB.
---

# Release — budget-tracker

This app ships two ways from the same build: a web PWA (deployed via Vercel) and a
native Android shell (via Capacitor). There is no CI/release-automation in this repo
today — every step below is manual.

## 1. Version bump

Bump `"version"` in `package.json` (currently versioned ad hoc — check `git log
-p -- package.json` if you need the last bump's convention). Confirm with the user
whether this is a patch/minor/major bump before editing; don't guess silently.

## 2. Production web build

```bash
npm run build
```

Outputs to `build/`. This also surfaces any ESLint warnings CRA considers build-time
errors — treat a failed build as a blocker, not just the APK step.

## 3. Web deploy (Vercel)

A `.vercel/` project link already exists in this repo (`.vercel/project.json`), so
`vercel` CLI deploys target the existing linked project. **Confirm with the user
before deploying** — this pushes to a shared/live environment, not a local artifact.

```bash
vercel --prod   # only after explicit user confirmation
```

If `vercel` CLI isn't installed or the user isn't authenticated, stop and ask rather
than trying to reconfigure the project link.

## 4. Android shell (Capacitor)

**The `android/` native project does not exist in this repo yet** — `@capacitor/android`,
`@capacitor/core`, and `@capacitor/cli` are installed as dependencies, but
`npx cap add android` has never been run. Check before assuming it exists:

```bash
test -d android && echo "exists" || echo "not initialized"
```

### First-time setup (only if `android/` is missing)

```bash
npx cap add android
```

This generates the native project from whatever `capacitor.config` exists (there
isn't one yet either — `npx cap add android` will create a minimal default; review
`appId`/`appName` with the user before committing it, since those become the
Android package name and can't be changed later without side effects).

### Every release after that

```bash
npm run build          # refresh build/ first
npx cap sync android    # copies build/ into the native project + syncs plugins
npx cap open android     # opens Android Studio to build/sign the APK/AAB
```

Signing and Play Store upload are not configured in this repo — there's no
keystore or Gradle signing config present. Treat producing a signed release
APK/AAB as a manual Android Studio step the user drives themselves, not something
to script blindly; ask before creating or touching keystore files, since a lost or
mismatched signing key permanently breaks the ability to update an already-published
app.

## Checklist summary

- [ ] Version bumped in `package.json` (confirmed with user)
- [ ] `npm run build` succeeds with no new warnings
- [ ] Web: deployed via `vercel --prod` (confirmed with user first)
- [ ] Android: `android/` exists (ran `cap add android` once, if needed)
- [ ] Android: `npm run build && npx cap sync android` run against the latest build
- [ ] Android: signed build produced in Android Studio (user-driven)
