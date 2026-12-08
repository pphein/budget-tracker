import React, { useMemo, useState, useEffect } from 'react';
import { XMarkIcon } from '@heroicons/react/24/outline';
import { BarChart, Bar, Cell, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer } from 'recharts';
import useEscapeToClose from '../hooks/useEscapeToClose';
import Dropdown from './Dropdown';

const MONTH_NAMES = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
const DAY_NAMES   = ['Su','Mo','Tu','We','Th','Fr','Sa'];
const intlFmt     = new Intl.NumberFormat();
const fmtK        = (v) => (Math.abs(v) >= 1000 ? `${(v / 1000).toFixed(0)}k` : v);

const DayDetailModal = ({ year, month, day, records, onClose }) => {
  useEscapeToClose(!!day, onClose);
  if (!day) return null;

  const income  = records.reduce((s, t) => s + (t.type === 'income'  ? parseFloat(t.amount || 0) : 0), 0);
  const expense = records.reduce((s, t) => s + (t.type === 'expense' ? parseFloat(t.amount || 0) : 0), 0);
  const chartData = [
    { label: 'Income',  value: income,  fill: '#22c55e' },
    { label: 'Expense', value: expense, fill: '#ef4444' },
  ];
  const dateLabel = new Date(year, month - 1, day).toLocaleDateString('en-US', {
    weekday: 'short', month: 'short', day: 'numeric', year: 'numeric',
  });

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center" role="dialog" aria-modal="true">
      <div className="absolute inset-0 bg-black/40" onClick={onClose} />
      <div className="relative w-full max-w-lg bg-white dark:bg-gray-900 rounded-t-2xl max-h-[85vh] flex flex-col">
        <div className="flex items-center justify-between px-4 pt-4 pb-3 border-b border-gray-100 dark:border-gray-800 flex-shrink-0">
          <h2 className="text-base font-semibold text-gray-800 dark:text-white">{dateLabel}</h2>
          <button onClick={onClose} aria-label="Close" className="p-2 rounded-lg text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700">
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto px-4 py-3">
          {records.length === 0 ? (
            <p className="text-center text-sm text-gray-400 dark:text-gray-500 py-8">No transactions on this day.</p>
          ) : (
            <>
              <div className="w-full h-40 mb-4">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={chartData} margin={{ top: 4, right: 8, left: 0, bottom: 4 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#e5e7eb" />
                    <XAxis dataKey="label" tick={{ fontSize: 11 }} />
                    <YAxis tick={{ fontSize: 10 }} width={40} tickFormatter={fmtK} />
                    <Tooltip formatter={(v) => intlFmt.format(Math.round(v))} />
                    <Bar dataKey="value" radius={[4, 4, 0, 0]}>
                      {chartData.map((entry) => <Cell key={entry.label} fill={entry.fill} />)}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>

              <div className="flex items-center justify-around mb-4 text-center">
                <div>
                  <p className="text-xs text-gray-400 dark:text-gray-500">Income</p>
                  <p className="text-sm font-semibold text-green-600 dark:text-green-400">{intlFmt.format(Math.round(income))}</p>
                </div>
                <div>
                  <p className="text-xs text-gray-400 dark:text-gray-500">Expense</p>
                  <p className="text-sm font-semibold text-red-600 dark:text-red-400">{intlFmt.format(Math.round(expense))}</p>
                </div>
                <div>
                  <p className="text-xs text-gray-400 dark:text-gray-500">Net</p>
                  <p className={`text-sm font-semibold ${income - expense >= 0 ? 'text-green-600 dark:text-green-400' : 'text-red-600 dark:text-red-400'}`}>
                    {intlFmt.format(Math.round(income - expense))}
                  </p>
                </div>
              </div>

              <div className="space-y-1.5">
                {records.map((t) => (
                  <div key={t.id} className="flex items-center justify-between px-3 py-2 bg-gray-50 dark:bg-gray-800 rounded-lg">
                    <span className="text-sm text-gray-700 dark:text-gray-200">{t.tag}</span>
                    <span className={`text-sm font-medium ${t.type === 'income' ? 'text-green-600 dark:text-green-400' : 'text-red-600 dark:text-red-400'}`}>
                      {t.type === 'income' ? '+' : '-'}{intlFmt.format(parseFloat(t.amount || 0))}
                    </span>
                  </div>
                ))}
              </div>
            </>
          )}
        </div>
      </div>
    </div>
  );
};

// A full year × month calendar for one (year, month) pair. Split out so
// CashFlowCalendar can render one of these per selected month when the user
// has multiple months (and/or years) selected in the filter.
const MonthCalendar = ({ year, month, transactions }) => {
  const [selectedDay, setSelectedDay] = useState(null);

  const cal = useMemo(() => {
    const daysInMonth = new Date(year, month, 0).getDate();
    const firstDow    = new Date(year, month - 1, 1).getDay();

    const dayMap = {};
    transactions.forEach((t) => {
      const d = new Date(t.date);
      if (d.getFullYear() !== year || d.getMonth() + 1 !== month) return;
      const day = d.getDate();
      if (!dayMap[day]) dayMap[day] = { income: 0, expense: 0, records: [] };
      if (t.type === 'income')  dayMap[day].income  += parseFloat(t.amount || 0);
      if (t.type === 'expense') dayMap[day].expense += parseFloat(t.amount || 0);
      dayMap[day].records.push(t);
    });

    return { daysInMonth, firstDow, dayMap };
  }, [transactions, year, month]);

  const { daysInMonth, firstDow, dayMap } = cal;
  const now     = new Date();
  const isToday = (d) =>
    now.getFullYear() === year && now.getMonth() + 1 === month && now.getDate() === d;

  const getDayStyle = (day) => {
    const data = dayMap[day];
    if (!data) return 'bg-gray-50 dark:bg-gray-800 text-gray-400 dark:text-gray-500';
    const net = data.income - data.expense;
    if (net > 0)  return 'bg-green-100 dark:bg-green-900/40 text-green-700 dark:text-green-300';
    if (net < 0)  return 'bg-red-100 dark:bg-red-900/40 text-red-700 dark:text-red-300';
    return 'bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300';
  };

  const cells = [];
  for (let i = 0; i < firstDow; i++) cells.push(null);
  for (let d = 1; d <= daysInMonth; d++) cells.push(d);

  const tip = (day) => {
    const data = dayMap[day];
    if (!data) return '';
    return `Income: ${intlFmt.format(Math.round(data.income))}, Expense: ${intlFmt.format(Math.round(data.expense))}`;
  };

  return (
    <>
      {/* Day-of-week headers */}
      <div className="grid grid-cols-7 gap-1 mb-1">
        {DAY_NAMES.map((d) => (
          <div key={d} className="text-center text-xs text-gray-400 dark:text-gray-500 font-medium py-0.5">{d}</div>
        ))}
      </div>

      {/* Day cells */}
      <div className="grid grid-cols-7 gap-1">
        {cells.map((day, i) => {
          if (!day) return <div key={`e${i}`} />;
          const today = isToday(day);
          return (
            <button
              key={day}
              type="button"
              title={tip(day)}
              onClick={() => setSelectedDay(day)}
              className={`aspect-square flex items-center justify-center rounded-lg text-xs font-medium transition-colors cursor-pointer ${getDayStyle(day)} ${today ? 'ring-2 ring-[var(--primary-500)]' : ''}`}
            >
              <span className={today ? 'font-bold' : ''}>{day}</span>
            </button>
          );
        })}
      </div>

      {/* Legend */}
      <div className="flex items-center gap-4 mt-3 justify-center">
        {[
          { color: 'bg-green-100 dark:bg-green-900/40', label: 'Net positive' },
          { color: 'bg-red-100 dark:bg-red-900/40',   label: 'Net negative' },
          { color: 'bg-gray-50 dark:bg-gray-800 border border-gray-200 dark:border-gray-700', label: 'No activity' },
        ].map(({ color, label }) => (
          <div key={label} className="flex items-center gap-1.5">
            <div className={`w-3 h-3 rounded ${color}`} />
            <span className="text-xs text-gray-400 dark:text-gray-500">{label}</span>
          </div>
        ))}
      </div>

      <DayDetailModal
        year={year}
        month={month}
        day={selectedDay}
        records={selectedDay ? (dayMap[selectedDay]?.records || []) : []}
        onClose={() => setSelectedDay(null)}
      />
    </>
  );
};

const keyOf = ({ year, month }) => `${year}-${month}`;

const CashFlowCalendar = ({ transactions, filterYears, filterMonths }) => {
  const monthKeys = useMemo(() => {
    // "All years"/"all months" (empty filter) is too broad to render as a
    // calendar — keep the prior behavior of hiding the component then.
    if (filterYears.length === 0 || filterMonths.length === 0) return null;
    const combos = [];
    filterYears.forEach((year) => filterMonths.forEach((month) => combos.push({ year, month })));
    combos.sort((a, b) => a.year - b.year || a.month - b.month);
    return combos;
  }, [filterYears, filterMonths]);

  // Default to the latest selected month whenever the set of selected
  // months changes (e.g. the user adds/removes a month in the filter).
  const [activeKey, setActiveKey] = useState(null);
  useEffect(() => {
    if (!monthKeys || monthKeys.length === 0) { setActiveKey(null); return; }
    setActiveKey(keyOf(monthKeys[monthKeys.length - 1]));
  }, [monthKeys]);

  if (!monthKeys) return null;

  const active = monthKeys.find((k) => keyOf(k) === activeKey) || monthKeys[monthKeys.length - 1];

  return (
    <div className="bg-white dark:bg-gray-900 rounded-xl p-4 shadow-sm">
      <div className="flex items-center justify-between mb-3">
        <p className="text-xs font-semibold uppercase tracking-wide text-gray-400 dark:text-gray-500">
          Cash Flow
        </p>
        {monthKeys.length > 1 ? (
          <Dropdown
            value={activeKey}
            onChange={setActiveKey}
            align="right"
            options={monthKeys.map((k) => ({ value: keyOf(k), label: `${MONTH_NAMES[k.month - 1]} ${k.year}` }))}
            triggerClassName="flex items-center gap-1 text-xs font-medium text-gray-600 dark:text-gray-300 px-2 py-1 rounded-lg bg-gray-50 dark:bg-gray-800 border border-gray-200 dark:border-gray-700"
          />
        ) : (
          <span className="text-xs font-medium text-gray-500 dark:text-gray-400">
            {MONTH_NAMES[active.month - 1]} {active.year}
          </span>
        )}
      </div>
      <MonthCalendar key={keyOf(active)} year={active.year} month={active.month} transactions={transactions} />
    </div>
  );
};

export default CashFlowCalendar;
