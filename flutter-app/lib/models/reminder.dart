class Reminder {
  final int? id;
  final String name;
  final String dueDate;
  final double? amount;
  final String? notes;
  final bool dismissed;

  const Reminder({
    this.id,
    required this.name,
    required this.dueDate,
    this.amount,
    this.notes,
    this.dismissed = false,
  });

  bool get isOverdue =>
      !dismissed && DateTime.parse(dueDate).isBefore(DateTime.now());

  Reminder copyWith({bool? dismissed}) => Reminder(
        id: id,
        name: name,
        dueDate: dueDate,
        amount: amount,
        notes: notes,
        dismissed: dismissed ?? this.dismissed,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'dueDate': dueDate,
        'amount': amount,
        'notes': notes,
        'dismissed': dismissed ? 1 : 0,
      };

  factory Reminder.fromMap(Map<String, Object?> map) => Reminder(
        id: map['id'] as int?,
        name: map['name'] as String,
        dueDate: map['dueDate'] as String,
        amount: (map['amount'] as num?)?.toDouble(),
        notes: map['notes'] as String?,
        dismissed: (map['dismissed'] as int? ?? 0) == 1,
      );
}
