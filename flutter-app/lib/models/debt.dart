class Debt {
  final int? id;
  final String name;
  final double principal;
  final double paidAmount;
  final double? interestRate;
  final String? dueDate;

  const Debt({
    this.id,
    required this.name,
    required this.principal,
    this.paidAmount = 0,
    this.interestRate,
    this.dueDate,
  });

  double get remaining => (principal - paidAmount).clamp(0, double.infinity);
  bool get isPaidOff => remaining <= 0;

  Debt copyWith({
    int? id,
    String? name,
    double? principal,
    double? paidAmount,
    double? interestRate,
    String? dueDate,
  }) =>
      Debt(
        id: id ?? this.id,
        name: name ?? this.name,
        principal: principal ?? this.principal,
        paidAmount: paidAmount ?? this.paidAmount,
        interestRate: interestRate ?? this.interestRate,
        dueDate: dueDate ?? this.dueDate,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'principal': principal,
        'paidAmount': paidAmount,
        'interestRate': interestRate,
        'dueDate': dueDate,
      };

  factory Debt.fromMap(Map<String, Object?> map) => Debt(
        id: map['id'] as int?,
        name: map['name'] as String,
        principal: (map['principal'] as num).toDouble(),
        paidAmount: (map['paidAmount'] as num?)?.toDouble() ?? 0,
        interestRate: (map['interestRate'] as num?)?.toDouble(),
        dueDate: map['dueDate'] as String?,
      );
}
