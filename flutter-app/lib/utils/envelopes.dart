import '../models/transaction.dart';
import '../models/transaction_type.dart';

class EnvelopeBalance {
  final double allocation;
  final double spent;
  final double available;
  const EnvelopeBalance({
    required this.allocation,
    required this.spent,
    required this.available,
  });
}

// Matches web's `spentInMonth` (src/utils/envelopes.js), with one deliberate
// exception: web's version doesn't exclude soft-deleted transactions (its
// caller passes the raw, unfiltered `transactions` state — looks like an
// oversight, since a trashed expense would still count against envelope
// spend). Flutter's `transactionsProvider` already excludes soft-deleted
// rows at the repository boundary everywhere else in the app, so replicating
// that one quirk here would mean special-casing this single call site to
// fetch an `includeDeleted: true` list against the grain of the rest of the
// codebase — not worth it for an edge case nobody is likely relying on.
// Everything else (the tag-set and month-inclusion rules below) matches
// web exactly.
double _spentInMonth(List<Txn> transactions, String monthKey, String tag) {
  var sum = 0.0;
  for (final t in transactions) {
    if (t.type == TransactionType.expense && t.tag == tag && t.date.substring(0, 7) == monthKey) {
      sum += t.amount;
    }
  }
  return sum;
}

/// True envelope budgeting: every month that has at least one allocation
/// entry, up to and including [monthKey], folds forward
/// `available += allocation - spent` per tag — ported 1:1 from web's
/// `computeEnvelopeBalances` (src/utils/envelopes.js), including its two
/// quirks: (1) the tag set comes ONLY from months with an allocation entry,
/// never from raw spending — a tag spent but never budgeted is omitted
/// entirely, even though it may be effectively "overspent"; (2) if
/// [monthKey] itself has no allocation entry for any tag, it's silently
/// excluded from `months` — so neither its allocation nor its spend gets
/// folded into `available` for that case, even when other, earlier months
/// are being carried forward.
Map<String, EnvelopeBalance> computeEnvelopeBalances({
  required String monthKey, // YYYY-MM
  required List<Txn> transactions,
  required Map<String, Map<String, double>> allocationsByMonth, // monthKey -> tag -> amount
}) {
  final months = allocationsByMonth.keys.where((m) => m.compareTo(monthKey) <= 0).toList()..sort();

  final tags = <String>{};
  for (final m in months) {
    tags.addAll(allocationsByMonth[m]!.keys);
  }

  final result = <String, EnvelopeBalance>{};
  for (final tag in tags) {
    var available = 0.0;
    var thisMonthAllocation = 0.0;
    var thisMonthSpent = 0.0;
    for (final m in months) {
      final allocation = allocationsByMonth[m]?[tag] ?? 0;
      final spent = _spentInMonth(transactions, m, tag);
      available += allocation - spent;
      if (m == monthKey) {
        thisMonthAllocation = allocation;
        thisMonthSpent = spent;
      }
    }
    result[tag] = EnvelopeBalance(
      allocation: thisMonthAllocation,
      spent: thisMonthSpent,
      available: available,
    );
  }
  return result;
}
