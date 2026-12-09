import React, { useEffect, useState } from 'react';
import { XMarkIcon } from '@heroicons/react/24/outline';
import useEscapeToClose from '../hooks/useEscapeToClose';

const toDateInputValue = (iso) => (iso ? iso.slice(0, 10) : '');

// Preview/edit table for statement-style receipts where OCR found multiple
// transaction lines (see parseStatementLines) — each row's type/tag/amount
// is only a guess, so every field stays editable before the bulk import.
const BatchReceiptModal = ({ isOpen, onClose, rows, allTags, onImport }) => {
  useEscapeToClose(isOpen, onClose);
  const [edited, setEdited] = useState([]);
  const [importing, setImporting] = useState(false);

  useEffect(() => {
    if (isOpen) {
      setEdited((rows || []).map((r) => ({ ...r, include: true })));
      setImporting(false);
    }
  }, [isOpen, rows]);

  if (!isOpen) return null;

  const updateRow = (i, patch) => {
    setEdited((prev) => prev.map((r, idx) => (idx === i ? { ...r, ...patch } : r)));
  };

  const included = edited.filter((r) => r.include);
  const valid = included.filter((r) => r.tag && r.amount);

  const handleImport = async () => {
    if (valid.length === 0) return;
    setImporting(true);
    try {
      await onImport(valid.map(({ include, ...r }) => ({ ...r, amount: parseFloat(r.amount) })));
    } finally {
      setImporting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-[100] flex items-end justify-center" role="dialog" aria-modal="true">
      <div className="absolute inset-0 bg-black/40" onClick={onClose} />
      <div className="relative w-full max-w-lg bg-white dark:bg-gray-900 rounded-t-2xl max-h-[90vh] flex flex-col">
        <div className="flex items-center justify-between px-4 pt-4 pb-3 border-b border-gray-100 dark:border-gray-800 flex-shrink-0">
          <h2 className="text-base font-semibold text-gray-800 dark:text-white">Review Scanned Transactions</h2>
          <button onClick={onClose} aria-label="Close" className="p-1.5 rounded-lg text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700">
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto px-4 py-3 space-y-3">
          <p className="text-xs text-gray-400 dark:text-gray-500">
            Found {edited.length} transaction{edited.length !== 1 ? 's' : ''} — this is a best guess from OCR, check each row before importing.
          </p>

          {edited.map((row, i) => {
            const typeTags = allTags.filter((t) => t.type === row.type);
            return (
              <div
                key={i}
                className={`rounded-xl border p-3 space-y-2 ${row.include ? 'border-gray-200 dark:border-gray-700' : 'border-gray-100 dark:border-gray-800 opacity-50'}`}
              >
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={row.include}
                    onChange={(e) => updateRow(i, { include: e.target.checked })}
                    className="w-4 h-4 flex-shrink-0"
                  />
                  <input
                    type="text"
                    value={row.notes}
                    onChange={(e) => updateRow(i, { notes: e.target.value })}
                    placeholder="Description"
                    className="flex-1 min-w-0 px-2 py-1.5 text-xs border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-700 dark:text-gray-200 focus:outline-none"
                  />
                </div>
                <div className="grid grid-cols-2 gap-2">
                  <select
                    value={row.type}
                    onChange={(e) => updateRow(i, { type: e.target.value, tag: '' })}
                    className="px-2 py-1.5 text-xs border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-200 focus:outline-none"
                  >
                    <option value="expense">Expense</option>
                    <option value="income">Income</option>
                  </select>
                  <input
                    type="number"
                    value={row.amount}
                    onChange={(e) => updateRow(i, { amount: e.target.value })}
                    className="px-2 py-1.5 text-xs border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-200 focus:outline-none"
                  />
                  <select
                    value={row.tag || ''}
                    onChange={(e) => updateRow(i, { tag: e.target.value })}
                    className="px-2 py-1.5 text-xs border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-200 focus:outline-none"
                  >
                    <option value="">Select category…</option>
                    {typeTags.map((t) => <option key={t.id} value={t.name}>{t.name}</option>)}
                  </select>
                  <input
                    type="date"
                    value={toDateInputValue(row.date)}
                    onChange={(e) => updateRow(i, { date: e.target.value ? new Date(e.target.value).toISOString() : row.date })}
                    className="px-2 py-1.5 text-xs border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-200 focus:outline-none"
                  />
                </div>
              </div>
            );
          })}
        </div>

        <div className="px-4 py-3 border-t border-gray-100 dark:border-gray-800 flex-shrink-0">
          <button
            onClick={handleImport}
            disabled={importing || valid.length === 0}
            className="w-full py-3 rounded-xl bg-[var(--primary-500)] active:bg-[var(--primary-600)] text-white text-sm font-semibold disabled:opacity-40"
          >
            {importing ? 'Importing…' : `Import ${valid.length} transaction${valid.length !== 1 ? 's' : ''}`}
          </button>
        </div>
      </div>
    </div>
  );
};

export default BatchReceiptModal;
