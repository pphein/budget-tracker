import { getTags, addTag, addTransaction } from '../db';
import { getAccounts, addAccount } from './accounts';
import { getBudgetLimits, setBudgetLimit } from './budgetLimits';

export const QR_MAX_BYTES = 2000;

// Small, unencrypted-by-design config share (tags/accounts/budget limits) —
// distinct from the encrypted full backup, which won't fit in a scannable QR.
export const buildQrPayload = async () => {
  const [tags, accounts] = await Promise.all([getTags(), Promise.resolve(getAccounts())]);
  const payload = {
    v: 1,
    tags: tags.map((t) => ({ name: t.name, type: t.type, colorIndex: t.colorIndex })),
    accounts: accounts.filter((a) => !a.archived).map((a) => ({ name: a.name, colorIndex: a.colorIndex })),
    budgetLimits: getBudgetLimits(),
  };
  const json = JSON.stringify(payload);
  return { json, tooLarge: new Blob([json]).size > QR_MAX_BYTES };
};

export const applyQrPayload = async (json) => {
  const data = JSON.parse(json);
  if (data.v !== 1) throw new Error('Unsupported payload version');

  const existingTags = await getTags();
  const existingNames = new Set(existingTags.map((t) => t.name.toLowerCase()));
  for (const t of data.tags || []) {
    if (!existingNames.has(t.name.toLowerCase())) {
      await addTag({ name: t.name, type: t.type, colorIndex: t.colorIndex ?? 0 });
    }
  }

  const existingAccounts = getAccounts();
  const existingAccountNames = new Set(existingAccounts.map((a) => a.name.toLowerCase()));
  for (const a of data.accounts || []) {
    if (!existingAccountNames.has(a.name.toLowerCase())) {
      addAccount({ name: a.name, colorIndex: a.colorIndex ?? 0 });
    }
  }

  Object.entries(data.budgetLimits || {}).forEach(([tag, limit]) => setBudgetLimit(tag, limit));

  return data;
};

// ─── Transaction sharing (cross-checking income/expense between app users) ──
// Separate `kind: 'txns'` discriminator so QRImportModal can tell this apart
// from the config payload above, which has no `kind` field. Compact keys —
// amount/attachment/accountId/cleared/fxRate are sender-local or too large
// for a scannable QR, so only what's meaningful to the recipient is included.
const TYPE_CODE = { expense: 'e', income: 'i' };
const TYPE_NAME = { e: 'expense', i: 'income' };

export const buildTxnsQrPayload = (records) => {
  const payload = {
    kind: 'txns',
    v: 1,
    tx: records.map((r) => {
      const t = { t: TYPE_CODE[r.type], g: r.tag, a: r.amount, d: (r.date || '').slice(0, 10) };
      if (r.notes)           t.n = r.notes;
      if (r.currency)        t.c = r.currency;
      if (r.origAmount != null) t.o = r.origAmount;
      return t;
    }),
  };
  const json = JSON.stringify(payload);
  return { json, tooLarge: new Blob([json]).size > QR_MAX_BYTES };
};

export const applyTxnsQrPayload = async (json) => {
  const data = JSON.parse(json);
  if (data.kind !== 'txns' || data.v !== 1 || !Array.isArray(data.tx)) {
    throw new Error('Unsupported payload');
  }
  for (const t of data.tx) {
    await addTransaction({
      type: TYPE_NAME[t.t] || 'expense',
      tag: t.g,
      amount: t.a,
      date: t.d,
      notes: t.n || '',
      currency: t.c,
      origAmount: t.o,
    });
  }
  return data.tx.length;
};
