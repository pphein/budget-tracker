import '../models/tag.dart';
import '../models/transaction_type.dart';

/// keyword -> tag name, checked against the user's current tag list before
/// use (so a guess is only applied if that tag actually exists).
const Map<String, String> keywordTags = {
  'restaurant': 'Dining Out', 'cafe': 'Coffee', 'coffee': 'Coffee',
  'grocery': 'Groceries', 'supermarket': 'Groceries', 'mart': 'Groceries',
  'taxi': 'Taxi Fee', 'grab': 'Taxi Fee', 'uber': 'Taxi Fee',
  'fuel': 'Fuel', 'petrol': 'Fuel', 'gas station': 'Fuel',
  'pharmacy': 'Medicine', 'clinic': 'Healthcare', 'hospital': 'Healthcare',
  'electric': 'Electricity', 'water bill': 'Water Bill',
  'internet': 'Internet', 'wifi': 'Internet',
  'phone': 'Phone Bill', 'mobile': 'Phone Bill',
  'hotel': 'Hotel', 'flight': 'Travel', 'airline': 'Travel',
  'gym': 'Gym', 'fitness': 'Gym',
  'cinema': 'Entertainment', 'movie': 'Entertainment',
  'clothes': 'Clothing', 'fashion': 'Clothing', 'apparel': 'Clothing',
  'salon': 'Personal Care', 'spa': 'Personal Care',
  'repair': 'Repairs', 'maintenance': 'Home Maintenance',
  'school': 'Education', 'tuition': 'Education',
  'insurance': 'Insurance', 'rent': 'Rent',
  'salary': 'Salary', 'payroll': 'Salary',
  'bonus': 'Overtime Pay', 'interest': 'Passive Income', 'dividend': 'Passive Income',
  'freelance': 'Passive Income', 'refund': 'Passive Income',
};

const List<String> incomeHints = ['credit', 'deposit', 'received', 'salary', 'refund', 'cr'];
const List<String> expenseHints = ['debit', 'payment', 'purchase', 'withdrawal', 'spent', 'dr'];

final RegExp _isoDate = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');
final RegExp _slashedDate = RegExp(r'\b(\d{1,2})/(\d{1,2})/(\d{2,4})\b');
final RegExp _namedMonthDate = RegExp(
    r'\b(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+(\d{2,4})\b',
    caseSensitive: false);
final RegExp _number = RegExp(r'[+-]?[\d,]+(?:\.\d+)?');

const _monthNames = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'
];

class ParsedReceipt {
  final double? amount;
  final String? date; // YYYY-MM-DD
  final Tag? tag;
  final String? merchantLine;
  const ParsedReceipt({this.amount, this.date, this.tag, this.merchantLine});
}

/// Single-total receipt: amount = last number on a line containing "total"
/// but not "subtotal" (searched bottom-up), falling back to the largest
/// number anywhere. Date tried ISO, then DD/MM/YYYY (never US MM/DD, to
/// avoid misparsing), then "DD Mon YYYY".
ParsedReceipt parseReceiptText(String text, List<Tag> tags) {
  final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

  double? amount;
  for (final line in lines.reversed) {
    final lower = line.toLowerCase();
    if (lower.contains('total') && !lower.contains('subtotal')) {
      final matches = _number.allMatches(line).toList();
      if (matches.isNotEmpty) {
        amount = double.tryParse(matches.last.group(0)!.replaceAll(',', ''));
        if (amount != null) break;
      }
    }
  }
  if (amount == null) {
    double? largest;
    for (final line in lines) {
      for (final m in _number.allMatches(line)) {
        final v = double.tryParse(m.group(0)!.replaceAll(',', ''));
        if (v != null && (largest == null || v > largest)) largest = v;
      }
    }
    amount = largest;
  }

  String? date = _extractDate(text);

  Tag? tag;
  final lowerText = text.toLowerCase();
  for (final entry in keywordTags.entries) {
    if (lowerText.contains(entry.key)) {
      final match = tags.where((t) => t.name == entry.value);
      if (match.isNotEmpty) {
        tag = match.first;
        break;
      }
    }
  }

  return ParsedReceipt(
    amount: amount,
    date: date,
    tag: tag,
    merchantLine: lines.isNotEmpty ? lines.first : null,
  );
}

String? _extractDate(String text) {
  final iso = _isoDate.firstMatch(text);
  if (iso != null) {
    return '${iso.group(1)}-${iso.group(2)}-${iso.group(3)}';
  }
  final slashed = _slashedDate.firstMatch(text);
  if (slashed != null) {
    final day = slashed.group(1)!.padLeft(2, '0');
    final month = slashed.group(2)!.padLeft(2, '0');
    var year = slashed.group(3)!;
    if (year.length == 2) year = '20$year';
    return '$year-$month-$day';
  }
  final named = _namedMonthDate.firstMatch(text);
  if (named != null) {
    final day = named.group(1)!.padLeft(2, '0');
    final monthIdx = _monthNames.indexOf(named.group(2)!.toLowerCase()) + 1;
    var year = named.group(3)!;
    if (year.length == 2) year = '20$year';
    return '$year-${monthIdx.toString().padLeft(2, '0')}-$day';
  }
  return null;
}

class StatementRow {
  final String date;
  final double amount;
  final TransactionType type;
  final String notes;
  final Tag? tag;
  const StatementRow({
    required this.date,
    required this.amount,
    required this.type,
    required this.notes,
    this.tag,
  });
}

/// Multi-row bank/wallet statement: each line independently needs both a
/// date and amount match to count. Amount prefers the last number not
/// overlapping the matched date's span, reading an explicit sign if
/// present. Type: explicit sign > keyword hint > default expense. Returns
/// [] if no line matches both a date and amount — signals the caller to
/// fall back to [parseReceiptText].
List<StatementRow> parseStatementLines(String text, List<Tag> tags) {
  final rows = <StatementRow>[];
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;

    final dateMatch = _isoDate.firstMatch(line) ??
        _slashedDate.firstMatch(line) ??
        _namedMonthDate.firstMatch(line);
    if (dateMatch == null) continue;

    final numberMatches = _number
        .allMatches(line)
        .where((m) => m.start >= dateMatch.end || m.end <= dateMatch.start)
        .toList();
    if (numberMatches.isEmpty) continue;

    final amountMatch = numberMatches.last;
    final rawAmount = amountMatch.group(0)!;
    final hasSign = rawAmount.startsWith('+') || rawAmount.startsWith('-');
    final amount = double.tryParse(rawAmount.replaceAll(',', '').replaceAll('+', ''));
    if (amount == null) continue;

    final lower = line.toLowerCase();
    TransactionType type;
    if (hasSign) {
      type = rawAmount.startsWith('-') ? TransactionType.expense : TransactionType.income;
    } else if (RegExp(r'\bcr\b').hasMatch(lower) ||
        incomeHints.any((h) => lower.contains(h))) {
      type = TransactionType.income;
    } else if (RegExp(r'\bdr\b').hasMatch(lower) ||
        expenseHints.any((h) => lower.contains(h))) {
      type = TransactionType.expense;
    } else {
      type = TransactionType.expense;
    }

    var notes = line
        .replaceRange(dateMatch.start, dateMatch.end, '')
        .replaceAll(rawAmount, '')
        .replaceAll(RegExp(r'\b(cr|dr)\b', caseSensitive: false), '')
        .trim();
    notes = notes.replaceAll(RegExp(r'\s+'), ' ');

    Tag? tag;
    for (final entry in keywordTags.entries) {
      if (lower.contains(entry.key)) {
        final match = tags.where((t) => t.name == entry.value);
        if (match.isNotEmpty) {
          tag = match.first;
          break;
        }
      }
    }

    rows.add(StatementRow(
      date: _extractDate(line) ?? '',
      amount: amount.abs(),
      type: type,
      notes: notes,
      tag: tag,
    ));
  }
  return rows;
}
