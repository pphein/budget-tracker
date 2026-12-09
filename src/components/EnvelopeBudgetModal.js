import React, { useState, useEffect } from 'react';
import { XMarkIcon } from '@heroicons/react/24/outline';
import { getEnvelopeAllocations, setEnvelopeAllocation } from '../utils/envelopes';
import useEscapeToClose from '../hooks/useEscapeToClose';

const intlFmt = new Intl.NumberFormat();
const fmt = (n) => intlFmt.format(Math.round(n));

const EnvelopeBudgetModal = ({ isOpen, onClose, expenseTags, monthKey, income, onChange }) => {
  useEscapeToClose(isOpen, onClose);
  const [allocations, setAllocations] = useState({});

  useEffect(() => {
    if (isOpen) setAllocations(getEnvelopeAllocations());
  }, [isOpen]);

  const monthAllocations = allocations[monthKey] || {};
  const totalAllocated = Object.values(monthAllocations).reduce((s, v) => s + v, 0);
  const leftToAllocate = income - totalAllocated;

  const handleBlur = (tagName, value) => {
    const num = parseFloat(value) || 0;
    const updated = setEnvelopeAllocation(monthKey, tagName, num > 0 ? num : null);
    setAllocations(updated);
    onChange(updated);
  };

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 bg-gray-50 dark:bg-gray-950 flex flex-col" role="dialog" aria-modal="true">
      {/* Header */}
      <div className="flex items-center justify-between px-4 py-4 border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 flex-shrink-0">
        <div>
          <h2 className="text-base font-semibold text-gray-800 dark:text-white">Envelope Budgeting</h2>
          <p className="text-xs text-gray-400 dark:text-gray-500 mt-0.5">Allocate {monthKey}'s income across categories</p>
        </div>
        <button
          onClick={onClose}
          aria-label="Close"
          className="p-1.5 rounded-lg text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700"
        >
          <XMarkIcon className="w-5 h-5" />
        </button>
      </div>

      {/* Zero-based indicator */}
      <div className="px-4 py-3 bg-white dark:bg-gray-900 border-b border-gray-100 dark:border-gray-800">
        <div className="flex items-center justify-between">
          <span className="text-xs text-gray-400 dark:text-gray-500">Income this month</span>
          <span className="text-sm font-medium text-gray-700 dark:text-gray-200">{fmt(income)} MMK</span>
        </div>
        <div className="flex items-center justify-between mt-1">
          <span className="text-xs text-gray-400 dark:text-gray-500">Left to allocate</span>
          <span className={`text-sm font-semibold ${leftToAllocate === 0 ? 'text-emerald-500' : leftToAllocate < 0 ? 'text-red-500' : 'text-orange-500'}`}>
            {fmt(leftToAllocate)} MMK
          </span>
        </div>
      </div>

      <div className="flex-1 overflow-y-auto p-4">
        {expenseTags.length === 0 ? (
          <p className="text-center text-sm text-gray-400 dark:text-gray-500 py-12">No expense categories found.</p>
        ) : (
          <div className="space-y-2">
            {expenseTags.map((tag) => (
              <div
                key={tag.id}
                className="flex items-center gap-3 bg-white dark:bg-gray-900 rounded-xl px-4 py-3 shadow-sm"
              >
                <span className="flex-1 text-sm text-gray-700 dark:text-gray-200">{tag.name}</span>
                <input
                  type="number"
                  placeholder="Not allocated"
                  defaultValue={monthAllocations[tag.name] || ''}
                  key={`${tag.name}-${monthKey}-${isOpen}`}
                  onBlur={(e) => handleBlur(tag.name, e.target.value)}
                  className="w-32 px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-gray-50 dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none text-right"
                  min="0"
                />
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

export default EnvelopeBudgetModal;
