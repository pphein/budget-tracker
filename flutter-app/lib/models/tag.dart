import 'transaction_type.dart';

class Tag {
  final int? id;
  final String name;
  final TransactionType type;
  final int colorIndex;

  const Tag({
    this.id,
    required this.name,
    required this.type,
    required this.colorIndex,
  });

  Tag copyWith({int? id, String? name, TransactionType? type, int? colorIndex}) =>
      Tag(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        colorIndex: colorIndex ?? this.colorIndex,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type.value,
        'colorIndex': colorIndex,
      };

  factory Tag.fromMap(Map<String, Object?> map) => Tag(
        id: map['id'] as int?,
        name: map['name'] as String,
        type: transactionTypeFromString(map['type'] as String),
        colorIndex: (map['colorIndex'] as int?) ?? 0,
      );
}
