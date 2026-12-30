class BudgetLimit {
  final String tagName;
  final double limitAmount;

  const BudgetLimit({required this.tagName, required this.limitAmount});

  Map<String, Object?> toMap() => {'tagName': tagName, 'limitAmount': limitAmount};

  factory BudgetLimit.fromMap(Map<String, Object?> map) => BudgetLimit(
        tagName: map['tagName'] as String,
        limitAmount: (map['limitAmount'] as num).toDouble(),
      );
}

class EnvelopeAllocation {
  final String monthKey; // YYYY-MM
  final String tagName;
  final double amount;

  const EnvelopeAllocation({
    required this.monthKey,
    required this.tagName,
    required this.amount,
  });

  Map<String, Object?> toMap() => {
        'monthKey': monthKey,
        'tagName': tagName,
        'amount': amount,
      };

  factory EnvelopeAllocation.fromMap(Map<String, Object?> map) =>
      EnvelopeAllocation(
        monthKey: map['monthKey'] as String,
        tagName: map['tagName'] as String,
        amount: (map['amount'] as num).toDouble(),
      );
}
