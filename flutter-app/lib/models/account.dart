class Account {
  final String id;
  final String name;
  final int colorIndex;
  final bool archived;

  const Account({
    required this.id,
    required this.name,
    required this.colorIndex,
    this.archived = false,
  });

  bool get isCash => id == 'cash';

  Account copyWith({String? name, int? colorIndex, bool? archived}) => Account(
        id: id,
        name: name ?? this.name,
        colorIndex: colorIndex ?? this.colorIndex,
        archived: archived ?? this.archived,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'colorIndex': colorIndex,
        'archived': archived ? 1 : 0,
      };

  factory Account.fromMap(Map<String, Object?> map) => Account(
        id: map['id'] as String,
        name: map['name'] as String,
        colorIndex: (map['colorIndex'] as int?) ?? 0,
        archived: (map['archived'] as int? ?? 0) == 1,
      );
}
