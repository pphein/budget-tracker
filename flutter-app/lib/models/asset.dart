enum AssetType { bank, gold, other }

AssetType assetTypeFromString(String value) {
  switch (value) {
    case 'gold':
      return AssetType.gold;
    case 'other':
      return AssetType.other;
    case 'bank':
    default:
      return AssetType.bank;
  }
}

extension AssetTypeX on AssetType {
  String get value => switch (this) {
        AssetType.bank => 'bank',
        AssetType.gold => 'gold',
        AssetType.other => 'other',
      };
}

class Asset {
  final int? id;
  final String name;
  final AssetType type;
  final double? value;
  final double? goldUnits;

  const Asset({
    this.id,
    required this.name,
    required this.type,
    this.value,
    this.goldUnits,
  });

  double valueOf(double goldPricePerUnit) =>
      type == AssetType.gold ? (goldUnits ?? 0) * goldPricePerUnit : (value ?? 0);

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type.value,
        'value': value,
        'goldUnits': goldUnits,
      };

  factory Asset.fromMap(Map<String, Object?> map) => Asset(
        id: map['id'] as int?,
        name: map['name'] as String,
        type: assetTypeFromString(map['type'] as String),
        value: (map['value'] as num?)?.toDouble(),
        goldUnits: (map['goldUnits'] as num?)?.toDouble(),
      );
}
