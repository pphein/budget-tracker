import React, { useState } from 'react';
import { LineChart, Line, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer } from 'recharts';
import Dropdown from './Dropdown';
import { getTagColorClasses } from '../utils/tagColors';

const fmtCompact = (v) => new Intl.NumberFormat('en-US', { notation: 'compact', maximumFractionDigits: 1 }).format(v);

const TagTrendChart = ({ transactions, allTags }) => {
  const [selectedTag, setSelectedTag] = useState('');

  const expenseTags = allTags.filter((t) => t.type === 'expense');
  const tag = selectedTag || expenseTags[0]?.name || '';

  // Build last 12 months
  const now = new Date();
  const months = Array.from({ length: 12 }, (_, i) => {
    const d = new Date(now.getFullYear(), now.getMonth() - 11 + i, 1);
    return {
      year: d.getFullYear(),
      month: d.getMonth() + 1,
      label: d.toLocaleDateString('en-US', { month: 'short', year: '2-digit' }),
    };
  });

  const data = months.map(({ year, month, label }) => {
    const total = transactions
      .filter((t) => t.tag === tag && t.type === 'expense')
      .filter((t) => {
        const d = new Date(t.date);
        return d.getFullYear() === year && d.getMonth() + 1 === month;
      })
      .reduce((s, t) => s + parseFloat(t.amount || 0), 0);
    return { label, total };
  });

  if (expenseTags.length === 0) return null;

  return (
    <div className="bg-white dark:bg-gray-900 rounded-xl p-4 shadow-sm mb-3">
      <div className="flex items-center justify-between mb-3">
        <h3 className="text-sm font-semibold text-[var(--primary-600)] dark:text-[var(--primary-400)]">
          Category Trend (12 months)
        </h3>
        <Dropdown
          value={tag}
          onChange={setSelectedTag}
          align="right"
          options={expenseTags.map((t) => ({
            value: t.name,
            label: t.name,
            icon: <span className={`w-1.5 h-1.5 rounded-full flex-shrink-0 ${getTagColorClasses(t.colorIndex).dot}`} />,
          }))}
          triggerClassName="flex items-center gap-1.5 text-xs px-2 py-1 border border-gray-300 dark:border-gray-600 rounded-lg bg-gray-50 dark:bg-gray-700 text-gray-700 dark:text-gray-200 max-w-[130px]"
          renderTrigger={(selected) => (
            <span className="flex items-center gap-1.5 truncate">
              {selected?.icon}
              <span className="truncate">{selected?.label}</span>
            </span>
          )}
        />
      </div>
      <ResponsiveContainer width="100%" height={160}>
        <LineChart data={data} margin={{ top: 4, right: 4, left: 0, bottom: 0 }}>
          <CartesianGrid strokeDasharray="3 3" stroke="#e5e7eb" />
          <XAxis dataKey="label" tick={{ fontSize: 9 }} />
          <YAxis tick={{ fontSize: 9 }} width={46} tickFormatter={fmtCompact} />
          <Tooltip formatter={(v) => new Intl.NumberFormat().format(v)} labelStyle={{ fontSize: 11 }} />
          <Line
            type="monotone"
            dataKey="total"
            stroke="var(--primary-500)"
            strokeWidth={2}
            dot={{ r: 2, fill: 'var(--primary-500)' }}
            activeDot={{ r: 4 }}
          />
        </LineChart>
      </ResponsiveContainer>
    </div>
  );
};

export default TagTrendChart;
