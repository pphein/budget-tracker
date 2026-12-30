import 'transaction_type.dart';

enum RecurFrequency { daily, weekly, monthly, yearly }

RecurFrequency recurFrequencyFromString(String value) {
  switch (value) {
    case 'daily':
      return RecurFrequency.daily;
    case 'weekly':
      return RecurFrequency.weekly;
    case 'yearly':
      return RecurFrequency.yearly;
    case 'monthly':
    default:
      return RecurFrequency.monthly;
  }
}

extension RecurFrequencyX on RecurFrequency {
  String get value => switch (this) {
        RecurFrequency.daily => 'daily',
        RecurFrequency.weekly => 'weekly',
        RecurFrequency.monthly => 'monthly',
        RecurFrequency.yearly => 'yearly',
      };
}

class RecurringRule {
  final int? id;
  final bool active;
  final TransactionType type;
  final String tag;
  final double amount;
  final String notes;
  final String? accountId;
  final String? toAccountId;
  final RecurFrequency frequency;
  final String nextDate; // YYYY-MM-DD

  const RecurringRule({
    this.id,
    this.active = true,
    required this.type,
    required this.tag,
    required this.amount,
    this.notes = '',
    this.accountId,
    this.toAccountId,
    required this.frequency,
    required this.nextDate,
  });

  RecurringRule copyWith({
    int? id,
    bool? active,
    TransactionType? type,
    String? tag,
    double? amount,
    String? notes,
    String? accountId,
    String? toAccountId,
    RecurFrequency? frequency,
    String? nextDate,
  }) =>
      RecurringRule(
        id: id ?? this.id,
        active: active ?? this.active,
        type: type ?? this.type,
        tag: tag ?? this.tag,
        amount: amount ?? this.amount,
        notes: notes ?? this.notes,
        accountId: accountId ?? this.accountId,
        toAccountId: toAccountId ?? this.toAccountId,
        frequency: frequency ?? this.frequency,
        nextDate: nextDate ?? this.nextDate,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'active': active ? 1 : 0,
        'type': type.value,
        'tag': tag,
        'amount': amount,
        'notes': notes,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'frequency': frequency.value,
        'nextDate': nextDate,
      };

  factory RecurringRule.fromMap(Map<String, Object?> map) => RecurringRule(
        id: map['id'] as int?,
        active: (map['active'] as int? ?? 1) == 1,
        type: transactionTypeFromString(map['type'] as String),
        tag: map['tag'] as String,
        amount: (map['amount'] as num).toDouble(),
        notes: (map['notes'] as String?) ?? '',
        accountId: map['accountId'] as String?,
        toAccountId: map['toAccountId'] as String?,
        frequency: recurFrequencyFromString(map['frequency'] as String),
        nextDate: map['nextDate'] as String,
      );
}

/// Advances [date] (YYYY-MM-DD) forward by one [frequency] period, using
/// calendar-aware month/year math (matches the original app's `setMonth`/
/// `setFullYear` based advancement rather than fixed day counts).
DateTime advanceByFrequency(DateTime date, RecurFrequency frequency) {
  switch (frequency) {
    case RecurFrequency.daily:
      return date.add(const Duration(days: 1));
    case RecurFrequency.weekly:
      return date.add(const Duration(days: 7));
    case RecurFrequency.monthly:
      final year = date.year + (date.month == 12 ? 1 : 0);
      final month = date.month == 12 ? 1 : date.month + 1;
      return DateTime(year, month, date.day);
    case RecurFrequency.yearly:
      return DateTime(date.year + 1, date.month, date.day);
  }
}
