/**
 * Envelope / zero-based budgeting — additive and parallel to the simple
 * per-tag limits in budgetLimits.js (which HealthScoreCard/BudgetForecast
 * still use unchanged). Here the user allocates a fixed amount per tag for
 * a given month, and unspent/overspent amounts carry into the next month —
 * standard envelope-budgeting semantics: overspending a tag goes negative
 * and must be made up out of a future month's allocation, it does not just
 * reset to zero.
 */
const KEY = 'bt_envelope_allocations'; // { 'YYYY-MM': { tagName: amount } }

export const monthKeyOf = (isoDate) => isoDate.slice(0, 7);

export const getEnvelopeAllocations = () => {
  try {
    const s = localStorage.getItem(KEY);
    return s ? JSON.parse(s) : {};
  } catch { return {}; }
};

export const setEnvelopeAllocation = (monthKey, tagName, amount) => {
  const all = getEnvelopeAllocations();
  const month = { ...(all[monthKey] || {}) };
  if (!amount || amount <= 0) delete month[tagName];
  else month[tagName] = amount;
  const updated = { ...all, [monthKey]: month };
  if (Object.keys(month).length === 0) delete updated[monthKey];
  localStorage.setItem(KEY, JSON.stringify(updated));
  return updated;
};

const spentInMonth = (transactions, monthKey, tagName) =>
  transactions
    .filter((t) => t.type === 'expense' && t.tag === tagName && monthKeyOf(t.date) === monthKey)
    .reduce((sum, t) => sum + parseFloat(t.amount || 0), 0);

/**
 * For every tag allocated in any month up to and including `monthKey`,
 * folds forward allocation-minus-spend month by month so overspend/underspend
 * carries. Returns { [tagName]: { allocation, spent, available } } for the
 * target month only (allocation/spent are just this month's; available
 * includes carry-over from all prior months).
 */
export const computeEnvelopeBalances = (monthKey, transactions, allocations) => {
  const months = Object.keys(allocations).filter((m) => m <= monthKey).sort();
  const tags = new Set();
  months.forEach((m) => Object.keys(allocations[m]).forEach((t) => tags.add(t)));

  const result = {};
  tags.forEach((tag) => {
    let available = 0;
    let thisMonthAllocation = 0;
    let thisMonthSpent = 0;
    months.forEach((m) => {
      const allocation = allocations[m]?.[tag] || 0;
      const spent = spentInMonth(transactions, m, tag);
      available += allocation - spent;
      if (m === monthKey) { thisMonthAllocation = allocation; thisMonthSpent = spent; }
    });
    result[tag] = { allocation: thisMonthAllocation, spent: thisMonthSpent, available };
  });
  return result;
};
