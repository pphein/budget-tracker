---
status: done
source: idea.md
---

# Replace xlsx (SheetJS) with a lighter alternative

**Status:** ✅ done

## Why

`xlsx` is 800KB+ and has had licensing/supply-chain concerns historically; a lighter or safer alternative would shrink the bundle.

## Notes

- Done 2026-12-30: chose CSV-only export (matches the Flutter app). `App.js`'s
  `exportBalance` and `RecordList.js`'s `exportToCsv` share `src/utils/csvExport.js`
  (formula-injection guard, UTF-8 BOM for Burmese text in Excel; tests alongside).
  `xlsx` removed from `package.json`.
- Also fixed: `const { saveAs } = await import('file-saver')` is undefined in the
  webpack production bundle, so exports and `BackupExportModal.js`'s Download threw.
  Both now use the `default` export. Verified by clicking all three in headless Chrome.
