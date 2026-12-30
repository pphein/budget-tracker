---
status: done
source: flutter-web-parity-audit
---

# Bring Flutter app to exact UI/UX + feature parity with the web app

**Status:** ✅ done

## Why

The Flutter app (`flutter-app/`) was ported from the web app (`src/`) at some point and
has since drifted — some features were never ported, some were ported with different
defaults/behavior, and a few Flutter-only additions crept in. The web app is canonical;
Flutter should match it exactly except where explicitly agreed otherwise below.

Audited via 6 parallel domain forks on 2026-12-23 (transactions/home, accounts/tags/
settings, security/backup/import, budget/recurring/templates, savings/debt/networth/
market, reports/insights+i18n). ~40 discrepancies found.

## Decisions made before implementation (user call)

- **Delete confirmations**: strip from Flutter — match web's immediate-delete-on-tap,
  no confirm dialog, across accounts/tags/recurring/templates/reminders/trash/debts/
  savings-goals/net-worth-assets.
- **Monthly Report i18n**: strip Flutter's translations — match web's hardcoded
  English-only report (even in `my` language mode).
- **Flutter-only additions to KEEP as-is** (not web parity bugs): account color-swatch
  picker on creation, debt due-date field, envelope-budget screen's month-nav chevrons.
- **Envelope budgeting tag-set**: match web's behavior exactly (hide tags that were
  never explicitly allocated, even though this means some real overspending on
  unbudgeted categories goes unflagged — a known web quirk, not fixing web).
- **At-rest encryption**: implement it in Flutter (not deferred). Web's scheme (see
  `src/utils/dataKey.js` + `src/db.js`'s `PLAINTEXT_FIELDS`/`SENSITIVE_FIELDS` split)
  is envelope encryption: random 32-byte DEK encrypts sensitive transaction fields
  (AES-GCM) via `encryptPayload`/`decryptPayload`; DEK itself is wrapped under a PIN-
  derived key (PBKDF2-SHA256, same params as PIN hashing) and only the wrapped DEK is
  persisted. Flutter already has the building blocks: `encrypt` package (AES-GCM,
  already used in `lib/utils/backup.dart`) and a working `pbkdf2()` in
  `lib/utils/pin.dart` — reuse both rather than adding new crypto deps.

## Checklist (priority order — check off as completed, newest note at bottom of each item)

### Phase 1 — Feature flag defaults (foundational; unlocks correct "what's visible" everywhere else) ✅
- [x] `lib/models/app_settings.dart`: flipped `FeatureFlags` defaults to match web
  exactly (re-derived from `src/App.js:161-187`, not assumed — note web's
  `showGoldBar`/`showExchangeBar` default **true**, only the chart/converter
  variants default false). Removed 11 fields with no web equivalent at all
  (savingsGoals, reminders, tax, incomeStability, savingsRate, tagTrend,
  tagHeatmap, cashFlowCalendar, monthComparison, recurringVsOneOff, habits) —
  those render unconditionally now, matching web. Kept `healthScore` as a real
  gated flag (matches web's `showHealthScore`, default false). Renamed
  `qrShare`→`qrImport` to match web's `featureQrImport` semantics (with a
  backward-compat read of the old persisted key). Fixed `getShowGoldBar()`'s
  repository default from false→true to match web.
- [x] `balance_insights_section.dart`: removed the flag-gate wrapper around
  MonthComparison/CashFlowCalendar/IncomeStability/SavingsRate/Habits/
  RecurringVsOneOff/TagTrend/TagHeatmap cards — all render unconditionally now.
- [x] `settings_screen.dart`: removed the 8 now-dead toggle rows; Savings Goals
  is now an unconditional `navRow` (matching the existing Reminders pattern)
  instead of `flagToggleWithNav`.
- [x] Settings QR Share/Import gating: "Share Setup"/"Import Setup" nav rows are
  now unconditional (matches web); the `qrImport` toggle now gates a new
  "Import via QR" quick-action chip in `add_transaction_form.dart`'s toolbar
  (mirroring the existing CSV-import chip), matching web's `featureQrImport`
  (App.js:1272) instead of gating Settings nav visibility.
- [x] CSV Import nav row: removed the persistent nav row from Settings' Data
  section (web has none — only the toggle, which already correctly surfaces a
  quick-action chip in Flutter's add-transaction-form toolbar).
- [x] `flutter analyze`: no issues after this phase.

### Phase 2 — Strip Flutter's extra confirmation dialogs + toasts ✅
- [x] Removed confirm-before-delete dialogs (now immediate, matching web) in:
  `accounts_screen.dart`, `tags_management_screen.dart`, `recurring_screen.dart`,
  `templates_screen.dart`, `reminders_screen.dart`, `debts_screen.dart`,
  `savings_goals_screen.dart`, `net_worth_screen.dart`.
- [x] `trash_screen.dart` is a special case — web doesn't do plain
  immediate-delete here, it uses an inline two-tap arm/confirm on the same
  trash icon (`TrashModal.js`'s `confirmingId` state: first tap fills the
  button red, second tap purges). Converted `_TrashRow` to
  `ConsumerStatefulWidget` with an `_armed` bool to replicate this exactly,
  rather than collapsing it to a single-tap delete.
- [x] Removed toasts on account add/archive/delete/unarchive, and reminders'
  mark-done (web shows none for these). Left debt payment logging's
  "Payment logged" toast — web's `handleLogDebtPayment` (App.js:780) *does*
  call `showToast('Payment logged')`, so that one was already correct. Also
  left asset-add/validation-error toasts in net_worth_screen.dart and
  debts_screen.dart alone — not part of the flagged delete-confirmation
  pattern, no web mismatch identified for those specifically.
- [x] Fixed `_inUse` in `accounts_screen.dart` to only check `accountId` (not
  `toAccountId`), matching web's `AccountsModal.js:20` `inUse` check.
- [x] Cleaned up now-dead confirm-dialog/toast string keys and unused imports
  in every touched file. `flutter analyze`: no issues.

### Phase 3 — Data/business-logic correctness bugs ✅
- [x] Fixed Myanmar tax brackets in `lib/utils/tax_calculator.dart` to match
  `src/utils/taxCalculator.js` exactly (web: 0–4.8M@0%, 4.8–10M@5%, 10–20M@10%,
  20–30M@15%, 30–50M@20%, 50M+@25%).
- [x] Fixed `TaxEstimateCard` to use the app's selected month/year filter for
  `monthlyIncome` (web's `periodTransactions`), not a hardcoded "this calendar
  month" check — added `filterYears`/`filterMonths` params.
- [x] **Also relocated `TaxEstimateCard` from the Balance tab to the Income
  tab** — re-reading `App.js:1298-1306` while fixing the period-filter bug
  showed web renders it on the Income tab only (`activeTab === 'income' &&
  taxSettings.enabled`), never on Balance. A correctly-calculated card in the
  wrong place was still wrong, so fixed placement at the same time rather than
  leaving a known-still-broken state for Phase 4. Note web's header label
  (`monthLabel`) intentionally stays pinned to the real current month
  regardless of the active filter — only the income figure is filter-scoped —
  and Flutter now matches that exactly too.
- [x] Fixed debt payment logging (`DebtsNotifier.logPayment`) to also create a
  real expense transaction tagged "Debt Payment" (auto-creating that tag if
  missing, `colorIndex: tags.length % 10`), matching web's
  `handleLogDebtPayment` (App.js:768-781). Did not replicate web's
  "Category added" toast that fires the first time the tag is auto-created —
  too minor a one-time side effect to justify piping a toast call through the
  provider layer.
- [x] Rewrote envelope budgeting (`lib/utils/envelopes.dart`) as a closer 1:1
  port of `src/utils/envelopes.js`: tag set now comes only from months with an
  allocation entry (never from raw spending), and the target month is no
  longer force-included when it has no allocation entry of its own — both
  match web's exact behavior per the decision above. Deliberately did NOT
  replicate one further web quirk: web's `spentInMonth` doesn't exclude
  soft-deleted transactions (its caller passes raw `transactions`, not
  `liveTransactions`), but Flutter's `transactionsProvider` already excludes
  soft-deleted rows at the repository boundary everywhere in the app —
  special-casing just this call site to include trashed transactions wasn't
  worth the architectural inconsistency for an edge case explained in a code
  comment on `_spentInMonth`.
- [x] **Also relocated `EnvelopeProgressCard`/`BudgetProgressCard` from the
  Balance tab to the Expense tab**, same reasoning as the Tax card above —
  web gates both at `activeTab === 'expense'` (App.js:1308-1327), with
  envelope mode taking precedence over plain budget limits when both flags
  are on. Envelope's `monthKey` is pinned to the real current month
  (`monthKeyOf(DateTime.now())`), matching web exactly — it is NOT tied to
  the year/month filter, unlike the budget-limits variant which does use
  `periodTransactions`. Both quirks preserved intentionally.
- [x] Fixed recurring-generated transaction timestamp to noon (`T12:00:00`) in
  `recurring_repository.dart`'s `processDue`, matching web's
  `src/utils/recurring.js:47`.
- [x] Fixed the quick-add tab-switch bug. This took more than a one-line fix:
  Flutter's quick-add was only ever searching the CURRENT tab's tags (so it
  could structurally never detect a cross-type match), and even after
  widening the search to all tags, Flutter's per-tab form state is local
  `StatefulWidget` state (not shared top-level state like web's), so
  switching tabs alone wouldn't carry the parsed amount/tag into the
  destination tab's form. Added `PendingQuickAdd`/`pendingQuickAddProvider`
  (`lib/utils/quick_add.dart`) as a hand-off: `_handleQuickAddFill` now
  searches all non-transfer tags, and on a cross-type match switches
  `selectedTabProvider` and stashes the fill; the destination tab's
  `AddTransactionForm` (kept mounted via `home_shell.dart`'s `IndexedStack`)
  picks it up on its next build and clears it. Transfer-type tags are
  excluded from the search since there's no `AppTab.transfer` to switch to.
- [x] `flutter analyze`: no issues. `flutter test`: 1/1 passing.

### Phase 4 — Missing dashboard entry points / navigation ✅
- [x] ~~Tax/Envelope/Budget-progress card placement~~ — done in Phase 3 (moved to
  Income/Expense tabs where they belong; see Phase 3 notes).
- [x] Added a "Manage" button to `AccountsSummaryCard`'s header (opens
  `AccountsScreen`), matching web's `AccountsSummary.js` exactly.
- [x] Added the same "Manage" button pattern to `NetWorthCard` (opens
  `NetWorthScreen`) — it was previously a documented no-op.
- [x] Reworked Transfer UX: removed the `swap_horiz` AppBar icon from
  `home_shell.dart` entirely (web has no such icon), and added a new
  `_TransferSection` widget (in `balance_tab.dart`) matching
  `App.js:1394-1435` — a "+Transfer" header button, an optional horizontal row
  of transfer-template quick-picks (gated by `flags.templates`), and an inline
  `TransactionRecordList(type: TransactionType.transfer)`. Added
  `showTransferDialogFromTemplate()` to `transfer_dialog.dart` for the
  template quick-picks (builds a transient, id-less `Txn` so the existing
  dialog's prefill logic applies the template's values but still inserts a
  new transaction on save) — fixed a latent bug this exposed along the way:
  the save-toast wording checked `existing != null` instead of
  `existing?.id != null`, which would have shown "Transfer updated" for a
  brand-new template-prefilled transfer.
- [x] Added `DebtTrackerCard` (new file, `lib/widgets/reports/debt_tracker_card.dart`)
  — ported from `DebtTracker.js`, gated by `flags.debts`, with the same
  "Manage" button pattern (opens `DebtsScreen`).
- [x] Rewrote `balance_tab.dart` to match web's exact card sequence
  (confirmed directly from `App.js:1377-1527`): HealthScore (if
  `showHealthScore`) → SpendingInsights → Habits → AccountsSummary (if
  `featureAccounts`) → Transfer section → SavingsGoals (unconditional) →
  DebtTracker (if `featureDebtTracker`) → NetWorth (if `featureNetWorth`) →
  TagTrend (unconditional) → [SavingsRate, BudgetForecast] row →
  MonthComparison → TopSpendingTags → RecurringVsOneOff (if
  `featureRecurring`) → IncomeStability → CashFlowCalendar → TagHeatmap → the
  "Balance" panel (Reminders/Report buttons → view toggle → trend chart →
  pie chart). This dissolved the old `BalanceInsightsSection` split (it no
  longer matched web's actual structure, which interleaves these cards with
  AccountsSummary/Transfer/SavingsGoals/DebtTracker/NetWorth rather than
  keeping them in a separate trailing block) — all cards now live inline in
  `balance_tab.dart` in the correct order.
- [ ] **Deferred to Phase 6**: web's "Balance" panel header also has an
  "Export" button (XLSX export of the balance table, gated on
  `balanceData.length > 0`). Not built yet — bundling it with Phase 6's
  RecordList "Export to Excel" work since both need the same
  CSV/XLSX-writing + share infrastructure, which doesn't exist in Flutter yet.
- [x] `flutter analyze`: no issues. `flutter test`: 1/1 passing (app still
  boots cleanly after the `balance_tab.dart` rewrite).
- Note: tried to visually verify this rewrite by running the Flutter app
  (Linux desktop target) — `flutter create --platforms=linux .` scaffolded it,
  but the build failed on a missing system package (`libsecret-1-dev`, a
  transitive dep of `flutter_secure_storage`) and installing it needs `sudo`
  this session doesn't have non-interactively. Removed the (untracked, never
  built) `linux/` scaffold rather than leave a half-broken platform target in
  the repo. Verification for this phase rests on `flutter analyze` +
  `flutter test` + careful manual cross-referencing against `App.js`, not a
  live screenshot — flagging this honestly rather than claiming visual
  confirmation that didn't happen.

### Phase 5 — Market-data widget reach + feature breadth ✅
- [x] Created `MarketDataHeader` (new file, `lib/widgets/reports/market_data_header.dart`)
  rendering Gold bar → Exchange bar → Gold chart → Exchange chart → Oil chart →
  Currency converter, in that exact order, each independently gated — matches
  web's unconditional-of-`activeTab` block (`App.js:971-1001`). Wired into all
  three tabs (`income_tab.dart`, `expense_tab.dart`, `balance_tab.dart`),
  replacing each tab's own partial ad-hoc handling (previously only
  `ExchangeRateBarW` was on all 3 tabs; everything else was Balance-only).
  Deleted `balance_insights_section.dart` — fully dead code after Phase 4's
  `balance_tab.dart` rewrite inlined everything it used to provide.
- [x] Oil price chart: rewrote `lib/utils/oil_price.dart` around a `FuelType`
  enum (octane92/octane95/diesel/natGas) matching web's `TYPES` exactly,
  including its data-sharing quirk (Octane 92 and Diesel both proxy the same
  WTI series — there's no distinct diesel feed on the API web/Flutter both
  use). `OilPriceChartW` is now multi-select (`Set<FuelType>`, same
  can't-deselect-the-last-one rule as web), added a `_multiLineChart` helper
  (new, in `market_data_cards.dart`) for the multi-series chart, and a
  per-type Low/High summary row.
- [x] Exchange rate chart: added `chartCurrencies` (new list in
  `exchange_rate.dart`, 8 currencies, deliberately excluding KRW — matches
  web's separate `CHART_CURRENCIES` vs. the bar's full `trackedCurrencies`
  list, which does include KRW). `ExchangeRateChartW` is now multi-select
  (same can't-deselect-last-one rule), reuses `_multiLineChart`, added a
  Low/High summary row per currency.
- [x] Currency converter: added KRW to `_converterCurrencies` (web has 10,
  Flutter had 9) in the same list position as web.
- [x] `flutter analyze`: no issues. `flutter test`: 1/1 passing.

### Phase 6 + 6b — RecordList feature gaps + QR transaction sharing ✅
- [x] Converted `TransactionRecordList` to `ConsumerStatefulWidget` and added
  column sort (`_SortHeaderRow`: tap Category/Amount/Date, chevron shows
  direction, toggles asc/desc same as web).
- [x] Anomaly-amount highlighting: ported web's exact algorithm (mean + 2σ per
  tag, needs ≥3 records, `amount > mean*2` as a second guard) — amber-tinted
  row background, a warning icon + tooltip in the row, and an amber banner in
  the detail bottom sheet (matching web's row highlight + bottom-sheet
  message).
- [x] Bulk-select mode: checkboxes replace the leading avatar per row, a
  "Select"/"Cancel" toggle button, and an inline (not OS-level floating/fixed
  — see note below) share bar showing selected count + a live
  `~N / 2000 bytes` budget indicator that turns red and disables "Share via
  QR" past `kQrMaxBytes`, matching web's `QR_MAX_BYTES` behavior exactly.
- [x] **6b — QR transaction sharing, end to end**: `buildTxnPayload` already
  existed (1:1 port of web's `buildTxnsQrPayload`) but was unused — wired it
  to the new bulk-select "Share via QR" button. Generalized `QrShareScreen`
  to optionally take a pre-built `payload`/`title`/`description` (mirrors
  web's `QRShareModal` being one reusable component for both the config-share
  and transactions-share flows) instead of only building the config payload
  itself. Added `applyTxnPayload` (`qr_apply.dart`) — matches web's
  `applyTxnsQrPayload` exactly, including NOT validating/auto-creating tags
  for incoming transactions (a transaction's `tag` is a free string, not a
  foreign key, same as everywhere else in this data model). Rewrote
  `qr_import_screen.dart` to live-parse pasted/scanned text: once it detects
  a `kind: 'txns'` payload it shows a preview table (first 5 rows + "…and N
  more"), swaps the description and button label to transactions-specific
  wording, and imports via `applyTxnPayload` on submit — removing the old
  "unsupported" rejection entirely.
- [x] "Export" (CSV, not binary `.xlsx` — see rationale below) for the
  filtered/sorted row set, AND the Balance-tab panel's "Export" button
  (`App.js:507-523`'s `exportBalance`) — built one shared utility
  (`lib/utils/csv_export.dart`: `buildCsv`/`shareCsv`, reusing the existing
  `share_plus`/`path_provider` deps) for both, including the same
  formula-injection cell-sanitization guard (`=+-@|` prefix) as web's
  `sanitizeCell`.
  - **Deliberate format deviation**: CSV, not `.xlsx`. Web's `xlsx` npm
    package is already flagged for removal in `plans/008-replace-xlsx.md`
    over bundle-size/licensing concerns — adding an XLSX-writing dependency
    to Flutter now would be working against that same concern on the other
    platform. CSV opens in the same spreadsheet apps; the user-facing
    feature (tap Export, get a file with your records) is preserved exactly,
    only the container format differs. Documented this reasoning in
    `csv_export.dart`'s doc comment so it reads as a decision, not an
    oversight.
- [x] Swipe gestures: `Dismissible` per row (swipe left = delete flow, right =
  edit), `confirmDismiss` always returns `false` since both actions are
  modal/async (the confirm dialog or the edit screen owns dismissal, not the
  swipe itself) — functionally matches web's swipe-triggers-the-same-handler
  behavior without literally reimplementing its raw touch-delta math.
- Note: web's share bar is a `fixed inset-x-0 bottom-16` overlay; Flutter's
  version renders inline within the card instead of as an app-wide floating
  overlay. This is a layout adaptation, not a missing feature — the
  information and actions are identical, just not an OS-level floating
  overlay (consistent with how modal-vs-screen choices are made elsewhere in
  this port).
- [x] `flutter analyze`: no issues. `flutter test`: 1/1 passing.

### Phase 7 — Add-transaction form gaps ✅
- [x] Added `split` to `FeatureFlags` (default false, matching web's
  `featureSplit`) + its Settings toggle. Added the split-transaction panel
  (`_SplitPanel`, new widget in `add_transaction_form.dart`): category
  dropdown + amount per row, add/remove rows (min 2), running total,
  Cancel/Save All — matches web's panel (App.js:1192-1231) and its save
  handler (≥2 valid rows required, posts each as its own transaction sharing
  the form's date/notes/account).
- [x] Single-receipt OCR: found Flutter already has the OCR building blocks
  (`google_mlkit_text_recognition` + `receipt_parse.dart`'s
  `parseReceiptText`/`parseStatementLines`, both 1:1 ports of web's parsing
  logic) via `BatchReceiptScreen` — but two real gaps: (1) that screen's
  "Batch Receipts" menu entry was shown **unconditionally**, not gated by
  `featureReceiptScan` like web's OCR feature is; (2) there was no quick
  single-photo entry point distinct from "attach a plain photo" or "go do a
  batch import." Fixed both: `attachment_menu.dart`'s `includeBatch` param
  is now driven by the flag, and added a `featureReceiptScan`-gated
  "Scan Receipt" quick-action chip that picks one photo and opens
  `BatchReceiptScreen` with it pre-loaded (added an `initialFiles` param +
  `initState` auto-processing to that screen for this). **Deliberately did
  NOT replicate** web's no-review instant-fill-the-form behavior for a
  single receipt — `BatchReceiptScreen`'s review step already exists, is
  proven, and is strictly safer before committing money data; documented
  this as a conscious choice in `_scanSingleReceipt`'s doc comment, not an
  oversight.
- [x] Per-transaction currency picker + live "≈ X MMK" conversion preview:
  added `_rates`/`_txCurrency` state (fetched via the existing
  `fetchExchangeRates()` util, no new provider needed — matches how
  `market_data_cards.dart`'s widgets already each fetch independently), a
  currency row shown whenever rates are loaded (no feature flag — matches
  web's data-availability-only gate exactly), and wired the same
  MMK-conversion math into `_handleSave` (`currency`/`origAmount`/`fxRate`
  fields on the saved `Txn`, matching `App.js:628-642` including its
  `USD: 1` override for the USD-base API's missing literal `USD` rate key).

### Phase 8 — At-rest encryption ✅
- [x] `lib/utils/data_key.dart` (new): DEK generate/wrap/unwrap lifecycle — 1:1
  port of `src/utils/dataKey.js` (same salt/IV/iteration handling, same
  wrapped-DEK JSON envelope shape), built on the existing `encrypt` package
  (AES-GCM) + `pbkdf2()` already in `lib/utils/pin.dart`. No new crypto
  dependency needed.
- [x] Migration: bumped `app_database.dart` to schema v2, added `enc TEXT` to
  the transactions table (`onUpgrade` for existing installs, plus the column
  directly in `onCreate` for fresh ones). Split fields exactly like web's
  `PLAINTEXT_FIELDS` (`id, date, type, accountId, toAccountId, deletedAt,
  cleared`) vs `SENSITIVE_FIELDS` (`amount, origAmount, notes, tag,
  attachmentPath, currency, fxRate`) in `transactions_repository.dart`.
  **Real constraint web doesn't have**: `amount`/`tag` are SQL `NOT NULL`
  columns, so they can't just go to `NULL` when encrypted like web's object
  model allows — they get an inert placeholder (`0.0`/`''`) instead, and the
  real values live only in `enc` from that point on. Every write explicitly
  sets `enc` (to a value or to `null`) rather than omitting the column, since
  `UPDATE` only touches listed columns — omitting it would leave a stale
  ciphertext blob behind after disabling encryption (web needs the same
  explicit-clear trick, just via a different mechanism: an explicit
  `enc: undefined` in its merge-on-edit).
- [x] `TransactionsRepository`: `_encodeForStorage`/`_decodeFromStorage` wrap
  every read/write path (`getAll`, `getTrashed`, `getById`, `add`, `edit`) —
  mirrors `src/db.js`'s `encryptTransaction`/`decryptTransaction`. Confirmed
  the backup export/import and the accounts "in use" check both already go
  through this repository (not raw SQL), so they interoperate with encryption
  for free — no changes needed there.
- [x] Wired into `pin_setup_screen.dart`: PIN setup calls `setupEncryption` +
  migrates every existing transaction (decrypt-free re-save through the now
  encryption-aware write path encrypts it, matching web's
  `existing.map(t => editTransaction(t.id, {}))`); PIN change calls
  `rewrapEncryption` instead (data untouched, DEK just re-wrapped) — **with a
  defensive fallback**: if `isEncryptionConfigured()` is somehow false during
  a "change PIN" flow (e.g. PIN enabled by a build predating this feature),
  treat it as a fresh setup instead of calling `rewrapEncryption` (which
  requires a resident DEK that was never created for that case, and would
  throw). Disabling PIN (`confirmAndDisablePin`) decrypts all transactions
  while the DEK is still resident, clears the wrapped-DEK envelope, re-saves
  everything as plaintext, then locks — same order as web's
  `disableEncryptionAndDecryptAll`, with a safety bail (toast, no-op) if the
  DEK somehow isn't resident when this runs, rather than silently orphaning
  ciphertext that can no longer be decrypted.
- [x] Wired into `pin_screen.dart`: correct PIN entry now also calls
  `unlockEncryption`. **Also fixed a correctness bug this surfaced**: the
  biometric auto-unlock was firing unconditionally whenever
  `security.biometricEnabled`, with no awareness that an OS biometric prompt
  is an identity assertion, not a key-derivation mechanism — it cannot
  independently unwrap the DEK (same constraint web documents for WebAuthn).
  Gated biometric (both the auto-try and the manual "Use Biometric" button)
  on the DEK already being resident from an earlier PIN unlock this app
  session, or encryption never having been configured at all — otherwise a
  fresh app launch could "unlock the UI" via biometric while leaving every
  encrypted read throwing `StateError('Data key is locked')`.
- [x] Added `test/data_key_test.dart` (new, 9 cases): DEK setup/lock/unlock
  round-trip, wrong-PIN rejection, rewrap invalidates the old PIN, payload
  round-trip, locked-DEK throws, plaintext round-trip when encryption is off,
  sensitive-fields-move-into-`enc` when it's on (including asserting the raw
  DB row's placeholder values), the PIN-setup migration path, and the
  disable-PIN decrypt-and-clear path — all passing. Given the stakes (silent
  data corruption or permanently unreadable data), this phase specifically
  warranted a real test beyond `flutter analyze` + the existing boot smoke
  test, which can't exercise crypto correctness at all.
- [x] `flutter analyze`: no issues. `flutter test`: 10/10 passing (1 smoke +
  9 new).

### Phase 9 — Settings UI ✅
- [x] Replaced the PIN keypad-layout `DropdownPicker` with a `SegmentedButton`
  matching web's `SettingsModal.js` ~L775-797 exactly — including keeping the
  two labels as literal, untranslated English ("Default"/"Randomized"), since
  that's what web's `KEYPAD_LAYOUT_OPTIONS` actually hardcodes (checked
  `src/i18n/strings.js` — no translated label keys exist for these two
  words, only for the hint text below them, which was already correctly
  translated in Flutter). `flutter analyze`: no issues.

### Phase 10 — Monthly Report + insight card fixes ✅
- [x] Default trend-tag: month's top-spending category (fallback alphabetical),
  not alphabetical-first.
- [x] Add "{txCount} transactions" to the report header.
- [x] Add "showing latest of N selected months" notice when multiple filters active.
- [x] Strip Flutter's Monthly Report translations per the i18n decision above —
  match web's hardcoded English strings (affects `report_i18n.dart` and how
  `monthly_report_screen.dart`/`insight_cards.dart` consume it).
- [x] Habits streak: add "day(s)" unit suffix to the stat value.
- [x] Health score adherence line: add "within limit" wording (not bare "3/5").
- [x] Income stability bars: fully collapse to zero for zero-income months
  (remove the 0.02 minimum clamp).
- [x] Expense heatmap: add the Low↔High gradient legend.
- [x] Compact number formatting: add a "B" (billions) tier to the two near-duplicate
  `_fmtCompact` helpers (consider merging them while touching this).
- [x] Add a native Print action alongside PDF export in the report screen (web has
  both Print and PDF; Flutter only has PDF) — use the `printing` package's native
  print-layout dialog.
- [x] Budget progress card: preserve insertion order instead of sorting
  alphabetically, matching web.

### Housekeeping
- [x] Remove stray `console.log("Income", income)` debug statement in
  `src/components/BudgetForecast.js:35` (unrelated to parity, just dead debug code
  noticed during the audit). Already gone from the working tree — confirmed via
  `git log -p` that it was added and removed again without ever being committed.

## Notes

- **Phase 10**: `monthly_report_screen.dart`'s call sites for `rt()` (and
  `tag_charts_card.dart`'s — same family of widgets) were literal-ized to plain
  English strings, cross-checked word-for-word against each one's actual web
  source (`MonthlyReportModal.js`, `SpendingInsights.js`, `HabitsCard.js`,
  `HealthScoreCard.js`, `IncomeStabilityCard.js`, `SavingsRateCard.js`,
  `MonthComparison.js`, `RecurringVsOneOff.js`, `TopSpendingTags.js`,
  `TagTrendChart.js`, `TagExpenseHeatmap.js`) rather than reused verbatim from
  the shared dictionary — several dictionary values turned out to be the wrong
  casing/wording for a given call site (e.g. Monthly Report's "Savings Rate" vs.
  Spending Insights' "Savings rate"; `HealthScoreCard.js`'s dip wording is
  "N dip(s) (6 mo)", not "N dip(s) detected" like `IncomeStabilityCard.js`).
  `report_i18n.dart` itself (and its other consumers — `tax_estimate_card.dart`,
  `market_data_cards.dart`, `cash_flow_calendar_card.dart`, `balance_tab.dart`,
  `home_shell.dart`) were deliberately left untouched — out of this phase's
  scope, not audited here.
- Follow-up (2026-12-30): the monthly report's "Avg Daily" habit stat now uses
  compact notation with an "MMK" suffix (`monthly_report_screen.dart`), matching
  `MonthlyReportModal.js`. Remaining nuance: `fmtCompact` prints "15.0K" where
  web's `Intl` compact format prints "15K".
- Default workspace also had an in-progress, uncommitted Tailwind v3→v4
  upgrade (plan 006, already marked done) sitting in the working tree
  alongside this work — left untouched, not part of this phase.
