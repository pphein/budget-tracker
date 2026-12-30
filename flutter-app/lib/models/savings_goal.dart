class SavingsGoal {
  final int? id;
  final String name;
  final double targetAmount;
  final String? startDate;
  final String? deadline;

  const SavingsGoal({
    this.id,
    required this.name,
    required this.targetAmount,
    this.startDate,
    this.deadline,
  });

  SavingsGoal copyWith({
    int? id,
    String? name,
    double? targetAmount,
    String? startDate,
    String? deadline,
  }) =>
      SavingsGoal(
        id: id ?? this.id,
        name: name ?? this.name,
        targetAmount: targetAmount ?? this.targetAmount,
        startDate: startDate ?? this.startDate,
        deadline: deadline ?? this.deadline,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'targetAmount': targetAmount,
        'startDate': startDate,
        'deadline': deadline,
      };

  factory SavingsGoal.fromMap(Map<String, Object?> map) => SavingsGoal(
        id: map['id'] as int?,
        name: map['name'] as String,
        targetAmount: (map['targetAmount'] as num).toDouble(),
        startDate: map['startDate'] as String?,
        deadline: map['deadline'] as String?,
      );
}
