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
