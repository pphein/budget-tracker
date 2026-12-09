import React, { useState, useRef, useMemo } from 'react';
import { ChevronUpIcon, ChevronDownIcon, BanknotesIcon, PencilIcon, TrashIcon, XMarkIcon, ExclamationTriangleIcon, CheckCircleIcon } from '@heroicons/react/24/outline';
import { getTagColorClasses } from '../utils/tagColors';
import { buildTxnsQrPayload, QR_MAX_BYTES } from '../utils/qrShare';

const SortIcon = ({ column, sortKey, sortDir }) => {
  if (sortKey !== column) return <ChevronUpIcon className="w-3 h-3 inline ml-1 opacity-30" />;
  return sortDir === 'asc'
    ? <ChevronUpIcon className="w-3 h-3 inline ml-1 text-[var(--primary-500)]" />
    : <ChevronDownIcon className="w-3 h-3 inline ml-1 text-[var(--primary-500)]" />;
};

const intlFmt = new Intl.NumberFormat();
const fmt = (n) => intlFmt.format(n);

const RecordList = ({ type, records, allTags, handleDeleteTransaction, handleEditTransaction, formatDateTime, featureReconciliation, onToggleCleared, onShareSelected }) => {
  const [sortKey, setSortKey]           = useState('date');
  const [sortDir, setSortDir]           = useState('desc');
  const [activeRecord, setActiveRecord] = useState(null);
  const [selectMode, setSelectMode]     = useState(false);
  const [selectedIds, setSelectedIds]   = useState(() => new Set());
  const rowTouchX = useRef(null);
  const rowTouchY = useRef(null);

  const toggleSelected = (id) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id); else next.add(id);
      return next;
    });
  };

  const exitSelectMode = () => { setSelectMode(false); setSelectedIds(new Set()); };

  const toggleSort = (key) => {
    if (sortKey === key) setSortDir((d) => (d === 'asc' ? 'desc' : 'asc'));
    else { setSortKey(key); setSortDir('asc'); }
  };

  const sorted = useMemo(() => [...records].sort((a, b) => {
    let av = a[sortKey];
    let bv = b[sortKey];
    if (sortKey === 'date')   { av = new Date(av); bv = new Date(bv); }
    if (sortKey === 'amount') { av = Number(av);   bv = Number(bv);   }
    if (av < bv) return sortDir === 'asc' ? -1 : 1;
    if (av > bv) return sortDir === 'asc' ?  1 : -1;
    return 0;
  }), [records, sortKey, sortDir]);

  const totalAmount = useMemo(
    () => sorted.reduce((sum, r) => sum + Number(r.amount), 0),
    [sorted]
  );

  const selectedRecords = useMemo(
    () => sorted.filter((r) => selectedIds.has(r.id)),
    [sorted, selectedIds]
  );

  const sharePayload = useMemo(
    () => (selectedRecords.length > 0 ? buildTxnsQrPayload(selectedRecords) : null),
    [selectedRecords]
  );

  const tagColorMap = useMemo(() => {
    if (!allTags) return {};
    return Object.fromEntries(allTags.map((t) => [t.name, getTagColorClasses(t.colorIndex)]));
  }, [allTags]);

  const getColor = (tagName) => tagColorMap[tagName] ?? null;

  // Anomaly detection — flag records > mean + 2σ per tag (need ≥ 3 records per tag)
  const anomalyIds = useMemo(() => {
    const byTag = {};
    sorted.forEach((r) => {
      if (!byTag[r.tag]) byTag[r.tag] = [];
      byTag[r.tag].push({ id: r.id, amount: parseFloat(r.amount) });
    });
    const ids = new Set();
    Object.values(byTag).forEach((items) => {
      if (items.length < 3) return;
      const amounts = items.map((i) => i.amount);
      const mean = amounts.reduce((a, b) => a + b, 0) / amounts.length;
      const std  = Math.sqrt(amounts.reduce((a, b) => a + (b - mean) ** 2, 0) / amounts.length);
      items.forEach((item) => {
        if (item.amount > mean + 2 * std && item.amount > mean * 2) ids.add(item.id);
      });
    });
    return ids;
  }, [sorted]);

  // Prefix formula characters to prevent spreadsheet injection
  const sanitizeCell = (v) => {
    if (typeof v !== 'string') return v;
    return /^[=+\-@|]/.test(v) ? `'${v}` : v;
  };

  const exportToExcel = async () => {
    const [XLSX, { saveAs }] = await Promise.all([import('xlsx'), import('file-saver')]);
    const worksheet = XLSX.utils.json_to_sheet(
      sorted.map((r) => ({
        Category: sanitizeCell(r.tag),
        Amount: r.amount,
        Date:   r.date,
        Note:   sanitizeCell(r.notes || ''),
      }))
    );
    const workbook = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(workbook, worksheet, 'Records');
    const buf = XLSX.write(workbook, { bookType: 'xlsx', type: 'array' });
    saveAs(
      new Blob([buf], { type: 'application/octet-stream' }),
      `${type}_records_${new Date().toISOString().slice(0, 10)}.xlsx`
    );
  };

  if (sorted.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center py-16 text-gray-400 dark:text-gray-500">
        <BanknotesIcon className="w-16 h-16 mb-4 opacity-40" />
        <p className="text-base font-medium">No {type} records yet.</p>
        <p className="text-sm mt-1">Use the form above to add your first entry.</p>
      </div>
    );
  }

  let running = 0;
  const activeColor = activeRecord ? getColor(activeRecord.tag) : null;

  return (
    <>
      <div className="w-full overflow-x-auto">
        <table className="table-auto w-full border-collapse border border-gray-300 dark:border-gray-600 text-sm">
          <thead>
            <tr className="bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-200">
              <th
                className="border border-gray-300 dark:border-gray-600 px-3 py-2 cursor-pointer select-none text-left"
                onClick={() => toggleSort('tag')}
              >
                Category <SortIcon column="tag" sortKey={sortKey} sortDir={sortDir} />
              </th>
              <th
                className="border border-gray-300 dark:border-gray-600 px-3 py-2 cursor-pointer select-none text-right"
                onClick={() => toggleSort('amount')}
              >
                Amount <SortIcon column="amount" sortKey={sortKey} sortDir={sortDir} />
              </th>
              <th
                className="border border-gray-300 dark:border-gray-600 px-3 py-2 cursor-pointer select-none text-left"
                onClick={() => toggleSort('date')}
              >
                Date <SortIcon column="date" sortKey={sortKey} sortDir={sortDir} />
              </th>
              {/* Hidden on mobile */}
              <th className="hidden sm:table-cell border border-gray-300 dark:border-gray-600 px-3 py-2 text-right">
                Running
              </th>
              <th className="hidden sm:table-cell border border-gray-300 dark:border-gray-600 px-3 py-2 text-center">
                Actions
              </th>
            </tr>
          </thead>
          <tbody>
            {sorted.map((record, index) => {
              running += Number(record.amount);
              const runningSnapshot = running;
              const color    = getColor(record.tag);
              const isAnomaly = anomalyIds.has(record.id);
              return (
                <tr
                  key={record.id ?? index}
                  className={`cursor-pointer ${isAnomaly ? 'bg-amber-50 dark:bg-amber-900/10 hover:bg-amber-100 dark:hover:bg-amber-900/20' : 'hover:bg-gray-50 dark:hover:bg-gray-700/50'}`}
                  onTouchStart={(e) => {
                    if (selectMode) return;
                    rowTouchX.current = e.touches[0].clientX; rowTouchY.current = e.touches[0].clientY;
                  }}
                  onTouchEnd={(e) => {
                    if (selectMode) return;
                    if (rowTouchX.current === null) return;
                    const dx = e.changedTouches[0].clientX - rowTouchX.current;
                    const dy = e.changedTouches[0].clientY - rowTouchY.current;
                    rowTouchX.current = null; rowTouchY.current = null;
                    if (dx < -60) { handleDeleteTransaction(record); return; }
                    if (dx > 60)  { handleEditTransaction(record); return; }
                    // Anything else is a scroll (vertical drag, or horizontal
                    // movement too small to count as a swipe) — not a tap.
                    // Ignore it so scrolling the table doesn't pop open the
                    // detail sheet; a genuine tap (near-zero movement) still
                    // opens it here.
                    const TAP_SLOP = 10;
                    if (Math.abs(dx) < TAP_SLOP && Math.abs(dy) < TAP_SLOP) setActiveRecord(record);
                  }}
                  onClick={() => (selectMode ? toggleSelected(record.id) : setActiveRecord(record))}
                >
                  <td className="border border-gray-300 dark:border-gray-600 px-3 py-2">
                    <div className="flex items-center gap-1">
                      {selectMode && (
                        <input
                          type="checkbox"
                          checked={selectedIds.has(record.id)}
                          onChange={() => toggleSelected(record.id)}
                          onClick={(e) => e.stopPropagation()}
                          className="w-4 h-4 rounded accent-[var(--primary-500)] flex-shrink-0"
                        />
                      )}
                      {isAnomaly && <ExclamationTriangleIcon className="w-3.5 h-3.5 text-amber-500 flex-shrink-0" title="Unusually large amount" />}
                      {featureReconciliation && record.cleared && (
                        <CheckCircleIcon className="w-3.5 h-3.5 text-emerald-500 flex-shrink-0" title="Cleared" />
                      )}
                      {color ? (
                        <span className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full text-xs font-medium ${color.bg}`}>
                          <span className={`w-1.5 h-1.5 rounded-full flex-shrink-0 ${color.dot}`} />
                          {record.tag}
                        </span>
                      ) : (
                        <span className="text-gray-800 dark:text-gray-200">{record.tag}</span>
                      )}
                    </div>
                  </td>
                  <td className="border border-gray-300 dark:border-gray-600 px-3 py-2 text-right text-gray-800 dark:text-gray-200 font-medium">
                    {fmt(record.amount)}
                  </td>
                  <td className="border border-gray-300 dark:border-gray-600 px-3 py-2 text-gray-600 dark:text-gray-400 whitespace-nowrap">
                    {formatDateTime(record.date)}
                  </td>
                  {/* Hidden on mobile */}
                  <td className="hidden sm:table-cell border border-gray-300 dark:border-gray-600 px-3 py-2 text-right text-gray-400 dark:text-gray-500 text-xs">
                    {fmt(runningSnapshot)}
                  </td>
                  <td className="hidden sm:table-cell border border-gray-300 dark:border-gray-600 px-3 py-2">
                    <div className="flex gap-1 justify-center">
                      <button
                        className="bg-[var(--primary-500)] hover:bg-[var(--primary-600)] text-white px-2 py-1 rounded text-xs"
                        onClick={(e) => { e.stopPropagation(); handleEditTransaction(record); }}
                      >
                        Edit
                      </button>
                      <button
                        className="bg-red-500 hover:bg-red-600 text-white px-2 py-1 rounded text-xs"
                        onClick={(e) => { e.stopPropagation(); handleDeleteTransaction(record); }}
                      >
                        Del
                      </button>
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
          <tfoot>
            <tr className="bg-gray-100 dark:bg-gray-700 font-bold text-gray-700 dark:text-gray-200">
              <td className="border border-gray-300 dark:border-gray-600 px-3 py-2">Total</td>
              <td className="border border-gray-300 dark:border-gray-600 px-3 py-2 text-right">{fmt(totalAmount)}</td>
              <td className="border border-gray-300 dark:border-gray-600 px-3 py-2" />
              <td className="hidden sm:table-cell border border-gray-300 dark:border-gray-600 px-3 py-2" />
              <td className="hidden sm:table-cell border border-gray-300 dark:border-gray-600 px-3 py-2 text-center">
                <div className="flex gap-1 justify-center">
                  <button
                    onClick={exportToExcel}
                    className="bg-green-500 hover:bg-green-600 text-white px-3 py-1 rounded text-xs font-medium"
                  >
                    Export
                  </button>
                  <button
                    onClick={() => (selectMode ? exitSelectMode() : setSelectMode(true))}
                    className="bg-gray-500 hover:bg-gray-600 text-white px-3 py-1 rounded text-xs font-medium"
                  >
                    {selectMode ? 'Cancel' : 'Select'}
                  </button>
                </div>
              </td>
            </tr>
          </tfoot>
        </table>

        {/* Export/Select buttons — mobile only */}
        <div className="sm:hidden mt-3 flex justify-end gap-2">
          <button
            onClick={exportToExcel}
            className="bg-green-500 hover:bg-green-600 text-white px-4 py-2 rounded-lg text-xs font-medium"
          >
            Export
          </button>
          <button
            onClick={() => (selectMode ? exitSelectMode() : setSelectMode(true))}
            className="bg-gray-500 hover:bg-gray-600 text-white px-4 py-2 rounded-lg text-xs font-medium"
          >
            {selectMode ? 'Cancel' : 'Select'}
          </button>
        </div>
      </div>

      {/* Row action bottom-sheet (all screen sizes) */}
      {activeRecord && (
        <div className="fixed inset-0 z-50 flex flex-col justify-end">
          {/* Backdrop */}
          <div className="absolute inset-0 bg-black/40" onClick={() => setActiveRecord(null)} />

          {/* Sheet */}
          <div className="relative bg-white dark:bg-gray-900 rounded-t-2xl">
            {/* Drag handle */}
            <div className="flex justify-center pt-3 pb-1">
              <div className="w-10 h-1 rounded-full bg-gray-300 dark:bg-gray-600" />
            </div>

            {/* Header */}
            <div className="flex items-center justify-between px-4 py-3">
              <h3 className="text-base font-semibold text-gray-800 dark:text-white">Record</h3>
              <button
                onClick={() => setActiveRecord(null)}
                className="p-1.5 rounded-lg text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700"
              >
                <XMarkIcon className="w-5 h-5" />
              </button>
            </div>

            {/* Record detail */}
            <div className="px-4 pb-4 space-y-2">
              {anomalyIds.has(activeRecord?.id) && (
                <div className="flex items-center gap-2 px-3 py-2 bg-amber-50 dark:bg-amber-900/20 rounded-xl">
                  <ExclamationTriangleIcon className="w-4 h-4 text-amber-500 flex-shrink-0" />
                  <p className="text-xs text-amber-700 dark:text-amber-400">Unusually large for this category</p>
                </div>
              )}
              <div className="flex flex-wrap items-center gap-3">
                {activeColor ? (
                  <span className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-sm font-medium ${activeColor.bg}`}>
                    <span className={`w-2 h-2 rounded-full flex-shrink-0 ${activeColor.dot}`} />
                    {activeRecord.tag}
                  </span>
                ) : (
                  <span className="text-gray-700 dark:text-gray-200 font-medium">{activeRecord.tag}</span>
                )}
                <span className="text-gray-800 dark:text-gray-100 font-semibold">{fmt(activeRecord.amount)}</span>
                <span className="text-gray-400 dark:text-gray-500 text-sm">{formatDateTime(activeRecord.date)}</span>
                {featureReconciliation && activeRecord.cleared && (
                  <span className="inline-flex items-center gap-1 text-xs font-medium text-emerald-600 dark:text-emerald-400">
                    <CheckCircleIcon className="w-3.5 h-3.5" />
                    Cleared
                  </span>
                )}
              </div>
              {activeRecord.currency && (
                <p className="text-xs text-gray-400 dark:text-gray-500">
                  {new Intl.NumberFormat('en-US', { maximumFractionDigits: 4 }).format(activeRecord.origAmount)} {activeRecord.currency}
                  {' → '}
                  {fmt(activeRecord.amount)} MMK
                  {activeRecord.fxRate != null && (
                    <> &middot; 1 {activeRecord.currency} = {new Intl.NumberFormat('en-US', { maximumFractionDigits: 4 }).format(activeRecord.fxRate)} MMK</>
                  )}
                </p>
              )}
              {activeRecord.notes ? (
                <p className="text-sm text-gray-500 dark:text-gray-400 bg-gray-50 dark:bg-gray-800 px-3 py-2 rounded-lg">
                  {activeRecord.notes}
                </p>
              ) : null}
              {activeRecord.attachment && (
                <img
                  src={activeRecord.attachment}
                  alt="receipt"
                  className="w-full max-h-48 object-cover rounded-xl"
                />
              )}
            </div>

            {/* Action buttons */}
            <div className={`px-4 pb-8 grid gap-3 ${featureReconciliation ? 'grid-cols-3' : 'grid-cols-2'}`}>
              <button
                onClick={() => { setActiveRecord(null); handleEditTransaction(activeRecord); }}
                className="flex items-center justify-center gap-2 py-3 rounded-xl bg-[var(--primary-500)] hover:bg-[var(--primary-600)] text-white text-sm font-medium transition-colors"
              >
                <PencilIcon className="w-4 h-4" />
                Edit
              </button>
              {featureReconciliation && (
                <button
                  onClick={() => {
                    onToggleCleared(activeRecord);
                    setActiveRecord((r) => ({ ...r, cleared: !r.cleared }));
                  }}
                  className="flex items-center justify-center gap-2 py-3 rounded-xl bg-emerald-500 hover:bg-emerald-600 text-white text-sm font-medium transition-colors"
                >
                  <CheckCircleIcon className="w-4 h-4" />
                  {activeRecord.cleared ? 'Mark Pending' : 'Mark Cleared'}
                </button>
              )}
              <button
                onClick={() => { setActiveRecord(null); handleDeleteTransaction(activeRecord); }}
                className="flex items-center justify-center gap-2 py-3 rounded-xl bg-red-500 hover:bg-red-600 text-white text-sm font-medium transition-colors"
              >
                <TrashIcon className="w-4 h-4" />
                Delete
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Sticky share bar — select mode, once at least one row is checked */}
      {selectMode && selectedRecords.length > 0 && (
        <div className="fixed inset-x-0 bottom-16 z-50 px-4 pb-3 pt-3 bg-white dark:bg-gray-900 border-t border-gray-200 dark:border-gray-700 shadow-[0_-4px_12px_rgba(0,0,0,0.06)]">
          <div className="flex items-center justify-between mb-2">
            <span className="text-sm text-gray-600 dark:text-gray-300">
              {selectedRecords.length} selected
            </span>
            <span className={`text-xs ${sharePayload?.tooLarge ? 'text-red-500' : 'text-gray-400 dark:text-gray-500'}`}>
              ~{new Blob([sharePayload?.json || '']).size} / {QR_MAX_BYTES} bytes
              {sharePayload?.tooLarge && ' — deselect some'}
            </span>
          </div>
          <div className="flex gap-2">
            <button
              onClick={exitSelectMode}
              className="flex-1 py-2.5 rounded-xl bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-200 text-sm font-medium"
            >
              Done
            </button>
            <button
              onClick={() => { onShareSelected?.(selectedRecords); exitSelectMode(); }}
              disabled={sharePayload?.tooLarge}
              className="flex-1 py-2.5 rounded-xl bg-[var(--primary-500)] active:bg-[var(--primary-600)] text-white text-sm font-medium disabled:opacity-40"
            >
              Share via QR
            </button>
          </div>
        </div>
      )}
    </>
  );
};

export default React.memo(RecordList);
