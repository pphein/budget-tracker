// Heuristic receipt-text parser — not real NLP, tuned for how printed
// receipts/vouchers are laid out (a "TOTAL" line, a date somewhere near the
// top/bottom, a merchant name on the first line). See parseQuickAdd for the
// equivalent free-text parser this deliberately does NOT reuse — its
// word-overlap tag matcher doesn't fire for single keywords against
// multi-word tag names like "Food & Dining".

const NUMBER_RE = /\d[\d,]*(?:\.\d+)?/g;

const extractAmount = (lines) => {
  // Prefer the last number on a line that says "total" but not "subtotal"
  // — receipts list subtotal, tax, then total, in that order.
  for (let i = lines.length - 1; i >= 0; i--) {
    const line = lines[i];
    if (!/total/i.test(line) || /sub\s*total/i.test(line)) continue;
    const nums = line.match(NUMBER_RE);
    if (nums && nums.length > 0) {
      const n = parseFloat(nums[nums.length - 1].replace(/,/g, ''));
      if (!isNaN(n) && n > 0) return n;
    }
  }
  // Fall back to the largest number anywhere in the receipt.
  const all = lines.join('\n').match(NUMBER_RE) || [];
  const values = all.map((s) => parseFloat(s.replace(/,/g, ''))).filter((n) => !isNaN(n) && n > 0);
  return values.length > 0 ? Math.max(...values) : null;
};

// `new Date(string)` resolves slashed dates as US-style MM/DD/YYYY, which is
// wrong for this app's DD/MM/YYYY locale — build dates from the captured
// groups explicitly instead of handing the raw matched string to Date().
const DATE_PATTERNS = [
  { re: /\b(\d{4})-(\d{1,2})-(\d{1,2})\b/, build: (m) => new Date(+m[1], +m[2] - 1, +m[3]) },        // 2026-12-02
  { re: /\b(\d{1,2})[/.](\d{1,2})[/.](\d{4})\b/, build: (m) => new Date(+m[3], +m[2] - 1, +m[1]) },  // 02/12/2026 (DD/MM/YYYY)
  { re: /\b(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+(\d{4})\b/i, build: (m) => new Date(`${m[1]} ${m[2]} ${m[3]}`) }, // 02 Dec 2026 — unambiguous, named month
];

const extractDate = (text) => {
  for (const { re, build } of DATE_PATTERNS) {
    const m = text.match(re);
    if (!m) continue;
    const d = build(m);
    if (!isNaN(d)) return d.toISOString();
  }
  return null;
};

// Keyword -> tag name. Only a best-effort guess; only used if that tag
// actually exists in the caller's current tag list.
const KEYWORD_TAGS = [
  [['taxi', 'grab', 'uber', 'cab'], 'Taxi Fee'],
  [['mart', 'supermarket', 'grocery', 'groceries'], 'Groceries'],
  [['cafe', 'coffee', 'starbucks'], 'Coffee'],
  [['restaurant', 'diner', 'bistro', 'kitchen'], 'Dining Out'],
  [['kfc', 'mcdonald', 'burger', 'pizza', 'food'], 'Food & Dining'],
  [['pharmacy', 'drugstore', 'clinic', 'hospital'], 'Healthcare'],
  [['petrol', 'fuel', 'gas station', 'gasoline'], 'Fuel'],
  [['hotel', 'resort', 'inn'], 'Hotel'],
  [['airline', 'airways', 'flight'], 'Travel'],
  [['electric', 'electricity'], 'Electricity'],
  [['water bill', 'water supply'], 'Water Bill'],
  [['internet', 'wifi', 'broadband'], 'Internet'],
  [['mobile', 'telecom', 'phone bill'], 'Phone Bill'],
  [['cinema', 'movie', 'theatre', 'theater'], 'Entertainment'],
  [['gym', 'fitness'], 'Gym'],
  [['pet shop', 'veterinary', 'vet clinic'], 'Pet Care'],
  // Income-side keywords — only relevant to parseStatementLines below, since a
  // single scanned receipt (parseReceiptText) is always an expense.
  [['salary', 'payroll'], 'Salary'],
  [['freelance', 'contract work'], 'Freelance'],
  [['bonus'], 'Bonus'],
  [['interest'], 'Interest'],
  [['refund'], 'Refund'],
  [['gift'], 'Gift'],
];

const extractTag = (text, tags) => {
  const lower = text.toLowerCase();
  const tagNames = new Set((tags || []).map((t) => t.name));
  for (const [keywords, tagName] of KEYWORD_TAGS) {
    if (!tagNames.has(tagName)) continue;
    if (keywords.some((k) => lower.includes(k))) return tagName;
  }
  return null;
};

export const parseReceiptText = (text, tags) => {
  if (!text || !text.trim()) return { amount: null, date: null, tag: null, merchantLine: null };

  const lines = text.split('\n').map((l) => l.trim()).filter(Boolean);

  return {
    amount: extractAmount(lines),
    date: extractDate(text),
    tag: extractTag(text, tags),
    merchantLine: lines[0] || null,
  };
};

// ─── Multi-line statements (bank/wallet exports with one row per transaction) ──
// A single receipt has one total; a statement has a date on *every* line. Match
// per-line so each row's own date/amount/description can be pulled out, rather
// than the single whole-text scan parseReceiptText does.
const LINE_DATE_PATTERNS = [
  { re: /(\d{4})-(\d{1,2})-(\d{1,2})/, build: (m) => new Date(+m[1], +m[2] - 1, +m[3]) },          // 2026-12-02
  { re: /(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})/, build: (m) => new Date(+m[3], +m[2] - 1, +m[1]) },  // 02/12/2026 (DD/MM/YYYY)
  { re: /(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+(\d{4})/i, build: (m) => new Date(`${m[1]} ${m[2]} ${m[3]}`) }, // 02 Dec 2026
];

const INCOME_HINTS  = ['salary', 'received', 'deposit', 'refund', 'income', 'credit', 'bonus', 'interest', 'transfer from', 'payment received'];
const EXPENSE_HINTS = ['purchase', 'payment to', 'withdrawal', 'debit', 'transfer to', 'bill', 'fee', 'charge', 'spent', 'pos '];

// Statement rows usually end with the amount (last column); prefer the last
// valid number on the line and read a leading +/- as an explicit sign.
// `dateSpan` excludes the digits already claimed by the date match itself —
// otherwise a line with nothing but a date (no real amount) misreads its own
// day/month/year as a bogus amount.
const lineAmount = (line, dateSpan) => {
  const matches = [...line.matchAll(NUMBER_RE)];
  for (let i = matches.length - 1; i >= 0; i--) {
    const idx = matches[i].index;
    const raw = matches[i][0];
    if (dateSpan && idx >= dateSpan[0] && idx < dateSpan[1]) continue;
    const n = parseFloat(raw.replace(/,/g, ''));
    if (isNaN(n) || n <= 0) continue;
    const before = line.slice(Math.max(0, idx - 1), idx);
    const explicitSign = before === '-' ? 'expense' : before === '+' ? 'income' : null;
    return { amount: n, raw, explicitSign };
  }
  return null;
};

const guessLineType = (line, explicitSign) => {
  if (explicitSign) return explicitSign;
  const lower = line.toLowerCase();
  if (/\bcr\b/.test(lower) || INCOME_HINTS.some((k) => lower.includes(k))) return 'income';
  if (/\bdr\b/.test(lower) || EXPENSE_HINTS.some((k) => lower.includes(k))) return 'expense';
  return null;
};

// Returns one row per line that looks like a statement entry (has both a date
// and an amount). Empty array means "this doesn't look like a statement" —
// the caller should fall back to parseReceiptText for a single-total receipt.
export const parseStatementLines = (text, tags) => {
  if (!text || !text.trim()) return [];
  const rawLines = text.split('\n').map((l) => l.trim()).filter(Boolean);
  const results = [];

  for (const line of rawLines) {
    let dateMatch = null, dateBuild = null;
    for (const { re, build } of LINE_DATE_PATTERNS) {
      const m = line.match(re);
      if (m) { dateMatch = m; dateBuild = build; break; }
    }
    if (!dateMatch) continue;

    const dateSpan = [dateMatch.index, dateMatch.index + dateMatch[0].length];
    const amt = lineAmount(line, dateSpan);
    if (!amt) continue;

    const d = dateBuild(dateMatch);
    if (isNaN(d)) continue;

    const type = guessLineType(line, amt.explicitSign) || 'expense';
    const notes = line
      .replace(dateMatch[0], '')
      .replace(amt.raw, '')
      .replace(/[-+]/g, ' ')
      .replace(/\b(dr|cr)\b/gi, '')
      .replace(/\s{2,}/g, ' ')
      .trim();

    results.push({
      date: d.toISOString(),
      amount: amt.amount,
      type,
      tag: extractTag(line, (tags || []).filter((t) => t.type === type)),
      notes: notes || '',
    });
  }

  return results;
};
