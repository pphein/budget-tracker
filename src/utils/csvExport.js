// Prefix formula characters to prevent spreadsheet injection. Strings only, so
// negative numbers stay numeric.
const sanitizeCell = (v) =>
  typeof v === 'string' && /^[=+\-@|\t\r]/.test(v) ? `'${v}` : v;

const csvCell = (v) => {
  const s = String(sanitizeCell(v ?? ''));
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

export const buildCsv = (headers, rows) =>
  [headers, ...rows].map((row) => row.map(csvCell).join(',')).join('\r\n') + '\r\n';

export const downloadCsv = async (headers, rows, filename) => {
  // CommonJS module: webpack only exposes the function as `default` here.
  const { default: saveAs } = await import('file-saver');
  // The BOM makes Excel read the file as UTF-8 (needed for Burmese text).
  saveAs(new Blob(['\uFEFF', buildCsv(headers, rows)], { type: 'text/csv;charset=utf-8' }), filename);
};
