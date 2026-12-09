import React, { useState, useRef } from 'react';
import { XMarkIcon, PrinterIcon, ArrowDownTrayIcon } from '@heroicons/react/24/outline';
import { BarChart, Bar, LineChart, Line, XAxis, YAxis, Tooltip, ResponsiveContainer, Cell } from 'recharts';
import useEscapeToClose from '../hooks/useEscapeToClose';

const intlFmt  = new Intl.NumberFormat();
const intlFmtS = new Intl.NumberFormat('en-US', { notation: 'compact', maximumFractionDigits: 1 });
const fmt  = (n) => intlFmt.format(Math.round(Math.abs(n)));
const fmtS = (n) => intlFmtS.format(n);
const pctChange = (cur, prev) => prev > 0 ? (((cur - prev) / prev) * 100).toFixed(1) : null;
const DAY_NAMES    = ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'];
const MONTH_LABELS = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];

// Read a CSS variable from :root as a hex/rgb string
const cssVar = (name) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();

const hexToRgb = (hex) => {
  const m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex || '');
  return m ? [parseInt(m[1], 16), parseInt(m[2], 16), parseInt(m[3], 16)] : [59, 130, 246];
};

// Rasterize an on-screen recharts <svg> into a PNG data URL, so the PDF
// (which can't embed live SVG/DOM) can show the same chart the report
// displays on screen instead of omitting it. The SVG is rendered via a blob
// URL, which is an isolated document with no access to the main page's
// :root CSS variables — var(--primary-500) silently resolves to nothing
// there (SVG's fill then defaults to black), so resolved values must be
// substituted in literally before serializing.
const svgToPngDataUrl = (svgEl, cssVarValues = {}, scale = 2) => new Promise((resolve, reject) => {
  const rect = svgEl.getBoundingClientRect();
  const width = Math.max(1, Math.round(rect.width));
  const height = Math.max(1, Math.round(rect.height));
  let svgString = new XMLSerializer().serializeToString(svgEl);
  Object.entries(cssVarValues).forEach(([name, value]) => {
    svgString = svgString.split(`var(${name})`).join(value);
  });
  if (!svgString.includes('xmlns=')) {
    svgString = svgString.replace('<svg', '<svg xmlns="http://www.w3.org/2000/svg"');
  }
  const svgBlob = new Blob([svgString], { type: 'image/svg+xml;charset=utf-8' });
  const url = URL.createObjectURL(svgBlob);
  const img = new Image();
  img.onload = () => {
    const canvas = document.createElement('canvas');
    canvas.width = width * scale;
    canvas.height = height * scale;
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    URL.revokeObjectURL(url);
    resolve({ dataUrl: canvas.toDataURL('image/png'), width, height });
  };
  img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('Could not rasterize chart')); };
  img.src = url;
});

const Section = ({ title }) => (
  <div className="flex items-center gap-2 mt-5 mb-3">
    <div className="w-1 h-4 rounded-full bg-[var(--primary-500)]" />
    <p className="text-xs font-bold text-[var(--primary-600)] dark:text-[var(--primary-400)] uppercase tracking-wider">{title}</p>
  </div>
);

const StatCard = ({ label, value, sub, color }) => {
  const colorMap = {
    green:   'bg-green-50  dark:bg-green-900/20  border-green-200  dark:border-green-800',
    red:     'bg-red-50    dark:bg-red-900/20    border-red-200    dark:border-red-800',
    primary: 'bg-[var(--primary-50)] dark:bg-[var(--primary-900)]/20 border-[var(--primary-200)] dark:border-[var(--primary-800)]',
    neutral: 'bg-gray-50   dark:bg-gray-800       border-gray-200   dark:border-gray-700',
  };
  const valMap = {
    green:   'text-green-600   dark:text-green-400',
    red:     'text-red-600     dark:text-red-400',
    primary: 'text-[var(--primary-600)] dark:text-[var(--primary-400)]',
    neutral: 'text-gray-700    dark:text-gray-200',
  };
  return (
    <div className={`rounded-xl border p-3 ${colorMap[color] || colorMap.neutral}`}>
      <p className="text-xs text-gray-500 dark:text-gray-400 mb-1">{label}</p>
      <p className={`text-lg font-bold leading-tight ${valMap[color] || valMap.neutral}`}>{value}</p>
      {sub && <p className={`text-xs mt-0.5 ${sub.startsWith('+') ? 'text-green-500' : sub.startsWith('-') ? 'text-red-500' : 'text-gray-400 dark:text-gray-500'}`}>{sub}</p>}
    </div>
  );
};

const MonthlyReportModal = ({ isOpen, onClose, transactions, filterYears, filterMonths }) => {
  useEscapeToClose(isOpen, onClose);
  const [trendTag, setTrendTag] = useState('');
  const barChartWrapRef = useRef(null);
  const trendChartWrapRef = useRef(null);

  if (!isOpen) return null;

  const now = new Date();
  // Mirror CashFlowCalendar's rule: with multiple years/months selected,
  // report on the latest one rather than silently falling back to today's
  // real month (which previously had nothing to do with what the user had
  // filtered to). Only fall back to "today" when the filter is fully empty
  // ("all years"/"all months").
  const selectedCombos = (() => {
    if (filterYears.length === 0 || filterMonths.length === 0) return null;
    const combos = [];
    filterYears.forEach((year) => filterMonths.forEach((month) => combos.push({ year, month })));
    combos.sort((a, b) => a.year - b.year || a.month - b.month);
    return combos;
  })();
  const latestSelected  = selectedCombos?.[selectedCombos.length - 1] || null;
  const cy  = latestSelected ? latestSelected.year  : now.getFullYear();
  const cm  = latestSelected ? latestSelected.month : now.getMonth() + 1;
  const multipleSelected = (selectedCombos?.length || 0) > 1;
  const ly  = cm === 1 ? cy - 1 : cy;
  const lm  = cm === 1 ? 12 : cm - 1;
  const monthName = new Date(cy, cm - 1).toLocaleDateString('en-US', { month: 'long', year: 'numeric' });

  const inMonth = (iso, y, m) => {
    const d = new Date(iso);
    return d.getFullYear() === y && d.getMonth() + 1 === m;
  };

  const thisMonth = transactions.filter((t) => inMonth(t.date, cy, cm));
  const lastMonth = transactions.filter((t) => inMonth(t.date, ly, lm));

  // ── Spending Insights ────────────────────────────────────────────────────
  const income  = thisMonth.filter((t) => t.type === 'income').reduce((s, t) => s + parseFloat(t.amount || 0), 0);
  const expense = thisMonth.filter((t) => t.type === 'expense').reduce((s, t) => s + parseFloat(t.amount || 0), 0);
  const net     = income - expense;
  const lastInc = lastMonth.filter((t) => t.type === 'income').reduce((s, t) => s + parseFloat(t.amount || 0), 0);
  const lastExp = lastMonth.filter((t) => t.type === 'expense').reduce((s, t) => s + parseFloat(t.amount || 0), 0);
  const savings = income > 0 ? ((net / income) * 100) : null;
  const txCount = thisMonth.length;
  const incPct  = pctChange(income, lastInc);
  const expPct  = pctChange(expense, lastExp);

  // Tag breakdown — show the top 6 tags plus an "Other" row summing the
  // remainder, so the displayed amounts/percentages always add up to the
  // full expense total instead of silently dropping anything past #6.
  const tagTotals = thisMonth
    .filter((t) => t.type === 'expense')
    .reduce((acc, t) => { acc[t.tag] = (acc[t.tag] || 0) + parseFloat(t.amount || 0); return acc; }, {});
  const sortedTagTotals = Object.entries(tagTotals).sort((a, b) => b[1] - a[1]);
  const topTags       = sortedTagTotals.slice(0, 6);
  const otherTags      = sortedTagTotals.slice(6);
  const otherTagsTotal = otherTags.reduce((s, [, v]) => s + v, 0);
  const breakdownRows  = otherTags.length > 0
    ? [...topTags, [`Other (${otherTags.length} categor${otherTags.length !== 1 ? 'ies' : 'y'})`, otherTagsTotal]]
    : topTags;
  const topExpTag = sortedTagTotals[0]?.[0] || '—';

  // ── Habits (scoped to the report's month, cy/cm — these used to compute
  // from "today" regardless of which month's report was open, so a report
  // titled e.g. "June 2026" could show an "Avg Daily" figure that was
  // actually about today's spending instead) ───────────────────────────────
  const daysInReportMonth = new Date(cy, cm, 0).getDate();
  const isCurrentRealMonth = cy === now.getFullYear() && cm === now.getMonth() + 1;
  const daysElapsedInMonth = isCurrentRealMonth ? now.getDate() : daysInReportMonth;
  const avgDailySpend = expense / daysElapsedInMonth;

  let streak = 0;
  for (let i = 0; i < 12; i++) {
    let y = cy, m = cm - i;
    while (m <= 0) { m += 12; y -= 1; }
    const inc = transactions.filter((t) => t.type === 'income'  && inMonth(t.date, y, m)).reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    const exp = transactions.filter((t) => t.type === 'expense' && inMonth(t.date, y, m)).reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    if (inc - exp > 0) streak++; else break;
  }

  const dayTotals = Array(7).fill(0);
  thisMonth.filter((t) => t.type === 'expense')
    .forEach((t) => { dayTotals[new Date(t.date).getDay()] += parseFloat(t.amount || 0); });
  const peakDayIdx = dayTotals.indexOf(Math.max(...dayTotals));
  const peakDay    = Math.max(...dayTotals) > 0 ? DAY_NAMES[peakDayIdx] : '—';

  let bestSavingMonth = '—', bestNet = -Infinity;
  for (let i = 0; i < 12; i++) {
    let y = cy, m = cm - i;
    while (m <= 0) { m += 12; y -= 1; }
    const inc = transactions.filter((t) => t.type === 'income'  && inMonth(t.date, y, m)).reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    const exp = transactions.filter((t) => t.type === 'expense' && inMonth(t.date, y, m)).reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    const n = inc - exp;
    if (n > bestNet) { bestNet = n; bestSavingMonth = new Date(y, m - 1).toLocaleDateString('en-US', { month: 'short', year: 'numeric' }); }
  }

  // ── Tag trend ────────────────────────────────────────────────────────────
  const expenseTags    = [...new Set(transactions.filter((t) => t.type === 'expense').map((t) => t.tag))].sort();
  // Default to this month's top-spending tag (more useful at a glance than
  // whichever tag happens to be alphabetically first) once the user picks a
  // tag manually, that choice wins.
  const defaultTrendTag = (topExpTag !== '—' && expenseTags.includes(topExpTag)) ? topExpTag : (expenseTags[0] || '');
  const activeTrendTag  = trendTag || defaultTrendTag;
  const trendData      = Array.from({ length: 12 }, (_, i) => {
    let y = cy, m = cm - (11 - i);
    while (m <= 0) { m += 12; y -= 1; }
    const total = transactions
      .filter((t) => t.type === 'expense' && t.tag === activeTrendTag && inMonth(t.date, y, m))
      .reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    return { month: MONTH_LABELS[m - 1], total };
  });

  // ── Balance rows (last 12 months) — "Cumulative" is a running total that
  // starts from 0 at the first month shown, NOT the user's real account
  // balance (which would need everything before this 12-month window too).
  // Months with no activity are dropped to keep the table short; we keep a
  // count of how many so the UI can say so instead of silently shrinking.
  const balanceRowsAll = Array.from({ length: 12 }, (_, i) => {
    let y = cy, m = cm - (11 - i);
    while (m <= 0) { m += 12; y -= 1; }
    const inc = transactions.filter((t) => t.type === 'income'  && inMonth(t.date, y, m)).reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    const exp = transactions.filter((t) => t.type === 'expense' && inMonth(t.date, y, m)).reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    return { label: new Date(y, m - 1).toLocaleDateString('en-US', { month: 'short', year: 'numeric' }), income: inc, expense: exp, net: inc - exp };
  });
  const balanceRows = balanceRowsAll.filter((r) => r.income > 0 || r.expense > 0);
  const skippedMonthCount = balanceRowsAll.length - balanceRows.length;
  let carryOver = 0;

  // ── Print — print the live report DOM directly (see .print-area rule in
  // index.css) instead of serializing it into a blank popup window. That
  // used to lose almost all Tailwind styling (the popup had no stylesheet)
  // and broke chart colors (CSS vars were redefined under different names).
  // Printing the real page means every style — including dark/light-mode
  // color-coding and the recharts SVG fills — just works. We briefly force
  // light mode for the print itself since printed dark backgrounds waste ink
  // and can read poorly on paper; the app's on-screen theme is restored
  // right after the print dialog closes.
  const handlePrint = () => {
    const root = document.documentElement;
    const wasDark = root.classList.contains('dark');
    if (wasDark) root.classList.remove('dark');
    // The browser's print header/footer and "Save as PDF" default filename
    // both read the page title, so give it something meaningful for the
    // duration of the print instead of the app's generic "Budget Tracker".
    const prevTitle = document.title;
    document.title = `Report — ${monthName}`;
    const restore = () => {
      if (wasDark) root.classList.add('dark');
      document.title = prevTitle;
      window.removeEventListener('afterprint', restore);
    };
    window.addEventListener('afterprint', restore);
    window.print();
  };

  // ── Download PDF — a real file, not just the print dialog ─────────────────
  // Builds the SAME sections the on-screen/print report shows — it used to
  // only include 3 tables (Income/Expense/Net, tag breakdown, 12mo balance)
  // and silently drop the Spending Habits stats, both charts, and the
  // vs-previous-month context, so the downloaded file was a much thinner
  // document than the report the user had just looked at.
  const handleDownloadPdf = async () => {
    const [{ default: jsPDF }, { applyPlugin }] = await Promise.all([import('jspdf'), import('jspdf-autotable')]);
    applyPlugin(jsPDF);
    const primaryHex = cssVar('--primary-500') || '#3b82f6';
    const primary = hexToRgb(primaryHex);

    const doc = new jsPDF();
    const pageWidth    = doc.internal.pageSize.getWidth();
    const pageHeight   = doc.internal.pageSize.getHeight();
    const marginX      = 14;
    const contentWidth = pageWidth - marginX * 2;
    const bottomLimit  = pageHeight - 14;

    const headerHeight = multipleSelected ? 26 : 22;
    doc.setFillColor(...primary);
    doc.rect(0, 0, pageWidth, headerHeight, 'F');
    doc.setTextColor(255, 255, 255);
    doc.setFontSize(16);
    doc.text(monthName, marginX, 13);
    doc.setFontSize(9);
    doc.text(`${txCount} transaction${txCount !== 1 ? 's' : ''}`, marginX, 19);
    if (multipleSelected) {
      doc.setFontSize(7.5);
      doc.text(`Showing the latest of ${selectedCombos.length} selected months`, marginX, 23.5);
    }
    doc.setTextColor(30, 30, 30);

    let y = headerHeight + 6;

    const ensureSpace = (neededHeight) => {
      if (y + neededHeight > bottomLimit) {
        doc.addPage();
        y = 14;
      }
    };

    const addSectionTitle = (title) => {
      ensureSpace(10);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(10);
      doc.setTextColor(...primary);
      doc.text(title.toUpperCase(), marginX, y);
      doc.setFont('helvetica', 'normal');
      doc.setTextColor(30, 30, 30);
      y += 5;
    };

    // Rasterizes the on-screen recharts <svg> so the PDF can show the same
    // chart instead of omitting it (jsPDF can't embed live SVG/DOM).
    const addChartImage = async (wrapRef, maxHeightMm) => {
      const svg = wrapRef.current?.querySelector('svg');
      if (!svg) return;
      try {
        const { dataUrl, width, height } = await svgToPngDataUrl(svg, { '--primary-500': primaryHex });
        const ratio = height / width;
        let imgW = contentWidth;
        let imgH = imgW * ratio;
        if (imgH > maxHeightMm) { imgH = maxHeightMm; imgW = imgH / ratio; }
        ensureSpace(imgH + 4);
        doc.addImage(dataUrl, 'PNG', marginX, y, imgW, imgH);
        y += imgH + 6;
      } catch {
        // Couldn't rasterize the chart (e.g. no canvas support) — skip the
        // image rather than failing the whole export.
      }
    };

    // ── Spending Insights & Habits — only when this month has data; a fully
    // zeroed-out table for an empty month is just noise. ───────────────────
    if (thisMonth.length === 0) {
      addSectionTitle('Spending Insights');
      doc.setFontSize(9);
      doc.text(`No transactions in ${monthName}.`, marginX, y);
      y += 10;
    } else {
      addSectionTitle('Spending Insights');
      doc.autoTable({
        startY: y,
        margin: { left: marginX, right: marginX },
        head: [['Metric', 'Value', 'vs Prev Month']],
        body: [
          ['Income', fmt(income), incPct !== null ? `${parseFloat(incPct) >= 0 ? '+' : ''}${incPct}%` : '—'],
          ['Expense', fmt(expense), expPct !== null ? `${parseFloat(expPct) >= 0 ? '+' : ''}${expPct}%` : '—'],
          ['Net', `${net < 0 ? '-' : ''}${fmt(net)}`, '—'],
          ['Savings Rate', savings !== null ? `${savings.toFixed(1)}%` : '—', '—'],
        ],
        theme: 'grid',
        styles: { fontSize: 9 },
        headStyles: { fillColor: primary },
      });
      y = doc.lastAutoTable.finalY + 8;

      addSectionTitle('Spending Habits');
      doc.autoTable({
        startY: y,
        margin: { left: marginX, right: marginX },
        head: [['Metric', 'Value']],
        body: [
          ['Saving Streak', `${streak} month${streak !== 1 ? 's' : ''}`],
          [isCurrentRealMonth ? 'Avg Daily (MTD)' : 'Avg Daily', `${fmtS(avgDailySpend)} MMK`],
          ['Peak Spend Day', peakDay],
          ['Top Expense Category', topExpTag],
          ['Best Saving Month', bestSavingMonth],
        ],
        theme: 'grid',
        styles: { fontSize: 9 },
        headStyles: { fillColor: primary },
      });
      y = doc.lastAutoTable.finalY + 8;
    }

    // ── Expense Breakdown ───────────────────────────────────────────────────
    if (topTags.length > 0) {
      addSectionTitle('Expense Breakdown');
      await addChartImage(barChartWrapRef, 60);
      doc.autoTable({
        startY: y,
        margin: { left: marginX, right: marginX },
        head: [['Category', 'Amount', '%']],
        body: breakdownRows.map(([name, val]) => [
          name, fmt(val), expense > 0 ? `${((val / expense) * 100).toFixed(1)}%` : '0%',
        ]),
        theme: 'grid',
        styles: { fontSize: 9 },
        headStyles: { fillColor: primary },
      });
      y = doc.lastAutoTable.finalY + 8;
    }

    // ── Tag Trend ───────────────────────────────────────────────────────────
    if (expenseTags.length > 0) {
      addSectionTitle(`Category Trend (12 months) — ${activeTrendTag}`);
      await addChartImage(trendChartWrapRef, 55);
      y += 4;
    }

    // ── Balance ─────────────────────────────────────────────────────────────
    if (balanceRows.length > 0) {
      addSectionTitle('Balance (12 months)');
      doc.setFontSize(7.5);
      doc.setTextColor(140, 140, 140);
      let note = '"Cumulative" is a running total from the first month shown — not your actual account balance.';
      if (skippedMonthCount > 0) note += ` ${skippedMonthCount} month${skippedMonthCount !== 1 ? 's' : ''} with no activity hidden.`;
      const noteLines = doc.splitTextToSize(note, contentWidth);
      ensureSpace(noteLines.length * 3.5 + 4);
      doc.text(noteLines, marginX, y);
      doc.setTextColor(30, 30, 30);
      y += noteLines.length * 3.5 + 3;
      let running = 0;
      const totalIncome  = balanceRows.reduce((s, r) => s + r.income,  0);
      const totalExpense = balanceRows.reduce((s, r) => s + r.expense, 0);
      const totalNet      = balanceRows.reduce((s, r) => s + r.net,     0);
      doc.autoTable({
        startY: y,
        margin: { left: marginX, right: marginX },
        head: [['Month', 'Income', 'Expense', 'Net', 'Cumulative']],
        body: balanceRows.map((row) => {
          running += row.net;
          return [row.label, fmt(row.income), fmt(row.expense), `${row.net < 0 ? '-' : ''}${fmt(row.net)}`, `${running < 0 ? '-' : ''}${fmt(running)}`];
        }),
        foot: [[
          'Total',
          fmt(totalIncome),
          fmt(totalExpense),
          { content: `${totalNet < 0 ? '-' : ''}${fmt(totalNet)}`, colSpan: 2 },
        ]],
        theme: 'grid',
        styles: { fontSize: 9 },
        headStyles: { fillColor: primary },
        footStyles: { fillColor: [239, 246, 255], textColor: primary, fontStyle: 'bold' },
      });
    }

    doc.save(`report-${cy}-${String(cm).padStart(2, '0')}.pdf`);
  };

  return (
    <div className="print-area fixed inset-0 z-50 bg-white dark:bg-gray-900 flex flex-col print:static print:block print:h-auto" role="dialog" aria-modal="true">
      {/* Header */}
      <div
        className="flex items-center justify-between px-4 py-3 flex-shrink-0"
        style={{ background: 'var(--primary-500)' }}
      >
        <div>
          <h2 className="text-base font-bold text-white">Report</h2>
          <p className="text-xs text-white/70">{monthName} · {txCount} transaction{txCount !== 1 ? 's' : ''}</p>
          {multipleSelected && (
            <p className="text-[11px] text-white/60 mt-0.5">Showing the latest of {selectedCombos.length} selected months</p>
          )}
        </div>
        <div className="flex gap-2 print:hidden">
          <button
            onClick={handlePrint}
            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-white/20 hover:bg-white/30 text-white text-xs font-medium"
          >
            <PrinterIcon className="w-4 h-4" /> Print
          </button>
          <button
            onClick={handleDownloadPdf}
            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-white/20 hover:bg-white/30 text-white text-xs font-medium"
          >
            <ArrowDownTrayIcon className="w-4 h-4" /> PDF
          </button>
          <button
            onClick={onClose}
            aria-label="Close"
            className="p-1.5 rounded-lg bg-white/20 hover:bg-white/30 text-white"
          >
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>
      </div>

      {/* Body */}
      <div className="flex-1 overflow-y-auto px-4 py-4 print:overflow-visible print:h-auto">

        {/* ── Spending Insights & Habits — only when this month has data;
            otherwise these previously still rendered a full grid of zeroed
            stat cards right next to the "No transactions found" message
            below, which was redundant. ── */}
        {thisMonth.length === 0 ? (
          <p className="text-sm text-gray-400 dark:text-gray-500 text-center py-6">No transactions in {monthName}.</p>
        ) : (
        <>
        <Section title="Spending Insights" />
        <div className="grid grid-cols-2 gap-2 mb-1">
          <StatCard label="Income"  value={fmt(income)}  color="green"
            sub={incPct !== null ? `${parseFloat(incPct) >= 0 ? '+' : ''}${incPct}% vs prev` : null} />
          <StatCard label="Expense" value={fmt(expense)} color="red"
            sub={expPct !== null ? `${parseFloat(expPct) >= 0 ? '+' : ''}${expPct}% vs prev` : null} />
          <StatCard label="Net"
            value={`${net < 0 ? '-' : ''}${fmt(net)}`}
            color={net >= 0 ? 'primary' : 'red'} />
          <StatCard label="Savings Rate"
            value={savings !== null ? `${savings.toFixed(1)}%` : '—'}
            color={savings !== null && savings >= 0 ? 'primary' : 'red'} />
        </div>

        {/* ── Spending Habits ── */}
        <Section title="Spending Habits" />
        <div className="grid grid-cols-2 gap-2 mb-1">
          {[
            { label: 'Saving Streak',     value: `${streak} month${streak !== 1 ? 's' : ''}`, color: streak > 0 ? 'primary' : 'neutral' },
            { label: isCurrentRealMonth ? 'Avg Daily (MTD)' : 'Avg Daily', value: `${fmtS(avgDailySpend)} MMK`, color: 'neutral' },
            { label: 'Peak Spend Day',    value: peakDay,                                      color: 'neutral' },
            { label: 'Top Expense Category', value: topExpTag,                                 color: 'red'     },
            { label: 'Best Saving Month', value: bestSavingMonth,                              color: 'green'   },
          ].map(({ label, value, color }) => (
            <StatCard key={label} label={label} value={value} color={color} />
          ))}
        </div>
        </>
        )}

        {/* ── Expense Breakdown ── */}
        {topTags.length > 0 && (
          <>
            <Section title="Expense Breakdown" />
            <div ref={barChartWrapRef} className="bg-gray-50 dark:bg-gray-800 rounded-xl p-3 mb-2">
              <ResponsiveContainer width="100%" height={Math.max(100, breakdownRows.length * 28)}>
                <BarChart data={breakdownRows.map(([name, val]) => ({ name, val }))} layout="vertical"
                  margin={{ top: 0, right: 10, left: 0, bottom: 0 }}>
                  <XAxis type="number" tick={{ fontSize: 9 }} tickFormatter={fmtS} />
                  <YAxis type="category" dataKey="name" tick={{ fontSize: 10 }} width={76} />
                  <Tooltip
                    formatter={(v) => fmt(v)}
                    contentStyle={{ fontSize: 11, borderRadius: 8 }}
                  />
                  <Bar dataKey="val" radius={[0, 6, 6, 0]}>
                    {breakdownRows.map((_, i) => (
                      <Cell key={i} fill="var(--primary-500)" fillOpacity={1 - i * 0.13} />
                    ))}
                  </Bar>
                </BarChart>
              </ResponsiveContainer>
            </div>
            <div className="overflow-x-auto mb-1">
              <table className="w-full text-xs border-collapse">
                <thead>
                  <tr style={{ background: 'var(--primary-50)' }}>
                    <th className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-left text-[var(--primary-600)] dark:text-[var(--primary-400)]">Category</th>
                    <th className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-[var(--primary-600)] dark:text-[var(--primary-400)]">Amount</th>
                    <th className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-[var(--primary-600)] dark:text-[var(--primary-400)]">%</th>
                  </tr>
                </thead>
                <tbody>
                  {breakdownRows.map(([name, val], i) => (
                    <tr key={name} className={i % 2 === 0 ? 'bg-white dark:bg-gray-900' : 'bg-gray-50 dark:bg-gray-800/60'}>
                      <td className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-gray-700 dark:text-gray-300 font-medium">{name}</td>
                      <td className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-gray-700 dark:text-gray-300">{fmt(val)}</td>
                      <td className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-[var(--primary-600)] dark:text-[var(--primary-400)] font-medium">
                        {expense > 0 ? ((val / expense) * 100).toFixed(1) : 0}%
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </>
        )}

        {/* ── Tag Trend ── */}
        {expenseTags.length > 0 && (
          <>
            <Section title={`Category Trend (12 months) — ${activeTrendTag}`} />
            <div className="flex gap-2 overflow-x-auto pb-1 mb-2 print:hidden">
              {expenseTags.slice(0, 8).map((t) => (
                <button
                  key={t}
                  onClick={() => setTrendTag(t)}
                  className={`flex-shrink-0 px-2.5 py-1 rounded-lg text-xs font-medium transition-colors ${
                    activeTrendTag === t
                      ? 'bg-[var(--primary-500)] text-white'
                      : 'bg-gray-100 dark:bg-gray-800 text-gray-600 dark:text-gray-400 hover:bg-gray-200 dark:hover:bg-gray-700'
                  }`}
                >{t}</button>
              ))}
            </div>
            <div ref={trendChartWrapRef} className="bg-gray-50 dark:bg-gray-800 rounded-xl p-3 mb-1">
              <ResponsiveContainer width="100%" height={130}>
                <LineChart data={trendData} margin={{ top: 4, right: 10, left: 0, bottom: 0 }}>
                  <XAxis dataKey="month" tick={{ fontSize: 9 }} />
                  <YAxis tick={{ fontSize: 9 }} tickFormatter={fmtS} width={42} />
                  <Tooltip formatter={(v) => fmt(v)} contentStyle={{ fontSize: 11, borderRadius: 8 }} />
                  <Line
                    type="monotone" dataKey="total"
                    stroke="var(--primary-500)" strokeWidth={2.5}
                    dot={{ r: 3, fill: 'var(--primary-500)', strokeWidth: 0 }}
                    activeDot={{ r: 5 }}
                  />
                </LineChart>
              </ResponsiveContainer>
            </div>
          </>
        )}

        {/* ── Balance Table ── */}
        {balanceRows.length > 0 && (
          <>
            <Section title="Balance (12 months)" />
            <p className="text-[11px] text-gray-400 dark:text-gray-500 -mt-2 mb-2">
              "Cumulative" is a running total starting from the first month shown below — not your actual account balance.
              {skippedMonthCount > 0 && ` ${skippedMonthCount} month${skippedMonthCount !== 1 ? 's' : ''} with no activity are hidden.`}
            </p>
            <div className="overflow-x-auto mb-4">
              <table className="w-full text-xs border-collapse">
                <thead>
                  <tr style={{ background: 'var(--primary-500)' }}>
                    {['Month','Income','Expense','Net','Cumulative'].map((h, i) => (
                      <th key={h} className={`border border-[var(--primary-400)] px-2 py-2 font-semibold text-white ${i === 0 ? 'text-left' : 'text-right'}`}>{h}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {balanceRows.map((row, idx) => {
                    carryOver += row.net;
                    return (
                      <tr key={row.label} className={idx % 2 === 0 ? 'bg-white dark:bg-gray-900' : 'bg-gray-50 dark:bg-gray-800/60'}>
                        <td className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-gray-700 dark:text-gray-300 font-medium whitespace-nowrap">{row.label}</td>
                        <td className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-green-600 dark:text-green-400 font-medium">{fmt(row.income)}</td>
                        <td className="border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-red-600 dark:text-red-400 font-medium">{fmt(row.expense)}</td>
                        <td className={`border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right font-bold ${row.net >= 0 ? 'text-[var(--primary-600)] dark:text-[var(--primary-400)]' : 'text-red-600 dark:text-red-400'}`}>
                          {row.net < 0 ? '-' : ''}{fmt(row.net)}
                        </td>
                        <td className={`border border-gray-200 dark:border-gray-700 px-2 py-1.5 text-right text-xs font-semibold ${carryOver >= 0 ? 'text-[var(--primary-600)] dark:text-[var(--primary-400)]' : 'text-red-600 dark:text-red-400'}`}>
                          {carryOver < 0 ? '-' : ''}{fmt(carryOver)}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
                <tfoot>
                  <tr style={{ background: 'var(--primary-50)' }}>
                    <td className="border border-gray-200 dark:border-gray-700 px-2 py-2 font-bold text-[var(--primary-700)] dark:text-[var(--primary-300)]">Total</td>
                    <td className="border border-gray-200 dark:border-gray-700 px-2 py-2 text-right font-bold text-green-600 dark:text-green-400">
                      {fmt(balanceRows.reduce((s, r) => s + r.income, 0))}
                    </td>
                    <td className="border border-gray-200 dark:border-gray-700 px-2 py-2 text-right font-bold text-red-600 dark:text-red-400">
                      {fmt(balanceRows.reduce((s, r) => s + r.expense, 0))}
                    </td>
                    <td colSpan={2} className="border border-gray-200 dark:border-gray-700 px-2 py-2 text-right font-bold text-[var(--primary-600)] dark:text-[var(--primary-400)]">
                      {(() => { const t = balanceRows.reduce((s, r) => s + r.net, 0); return `${t < 0 ? '-' : ''}${fmt(t)}`; })()}
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </>
        )}

      </div>
    </div>
  );
};

export default MonthlyReportModal;
