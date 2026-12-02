import React from 'react';
import { computeEnvelopeBalances } from '../utils/envelopes';

const intlFmt = new Intl.NumberFormat();
const fmt = (n) => intlFmt.format(Math.round(n));

const EnvelopeProgress = ({ monthKey, transactions, allocations }) => {
  const balances = computeEnvelopeBalances(monthKey, transactions, allocations);
  const entries = Object.entries(balances);
  if (entries.length === 0) return null;

  return (
    <div className="bg-white dark:bg-gray-900 rounded-xl p-4 shadow-sm mb-3">
      <h3 className="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-3">
        Envelopes
      </h3>
      <div className="space-y-3">
        {entries.map(([tag, { allocation, spent, available }]) => {
          const pct  = allocation > 0 ? Math.min((spent / allocation) * 100, 100) : (spent > 0 ? 100 : 0);
          const over = available < 0;
          const warn = !over && allocation > 0 && pct >= 80;
          return (
            <div key={tag}>
              <div className="flex justify-between items-baseline mb-1">
                <span className="text-sm text-gray-700 dark:text-gray-200">{tag}</span>
                <span className={`text-xs font-medium ${over ? 'text-red-500' : warn ? 'text-orange-500' : 'text-gray-400 dark:text-gray-500'}`}>
                  {fmt(available)} available
                  {over && ' (overspent!)'}
                </span>
              </div>
              <div className="h-2 rounded-full bg-gray-100 dark:bg-gray-700 overflow-hidden">
                <div
                  className={`h-full rounded-full transition-all duration-500 ${
                    over ? 'bg-red-500' : warn ? 'bg-orange-400' : 'bg-emerald-500'
                  }`}
                  style={{ width: `${pct}%` }}
                />
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
};

export default React.memo(EnvelopeProgress);
