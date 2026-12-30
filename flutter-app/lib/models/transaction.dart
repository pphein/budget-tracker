import 'transaction_type.dart';

class Txn {
  final int? id;
  final String date; // ISO 8601
  final TransactionType type;
  final String accountId;
  final String? toAccountId;
  final String? deletedAt;
  final bool cleared;
  final double amount;
  final double? origAmount;
  final String notes;
  final String tag;
  final String? attachmentPath;
  final String? currency;
  final double? fxRate;

  const Txn({
    this.id,
    required this.date,
    required this.type,
    this.accountId = 'cash',
    this.toAccountId,
    this.deletedAt,
    this.cleared = false,
    required this.amount,
    this.origAmount,
    this.notes = '',
    required this.tag,
    this.attachmentPath,
    this.currency,
    this.fxRate,
  });

  Txn copyWith({
    int? id,
    String? date,
    TransactionType? type,
    String? accountId,
    String? toAccountId,
    String? deletedAt,
    bool? cleared,
    double? amount,
    double? origAmount,
    String? notes,
    String? tag,
    String? attachmentPath,
    String? currency,
    double? fxRate,
    bool clearDeletedAt = false,
    bool clearAttachment = false,
    bool clearToAccount = false,
  }) {
    return Txn(
      id: id ?? this.id,
      date: date ?? this.date,
      type: type ?? this.type,
      accountId: accountId ?? this.accountId,
      toAccountId: clearToAccount ? null : (toAccountId ?? this.toAccountId),
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      cleared: cleared ?? this.cleared,
      amount: amount ?? this.amount,
      origAmount: origAmount ?? this.origAmount,
      notes: notes ?? this.notes,
      tag: tag ?? this.tag,
      attachmentPath:
          clearAttachment ? null : (attachmentPath ?? this.attachmentPath),
      currency: currency ?? this.currency,
      fxRate: fxRate ?? this.fxRate,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date,
        'type': type.value,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'deletedAt': deletedAt,
        'cleared': cleared ? 1 : 0,
        'amount': amount,
        'origAmount': origAmount,
        'notes': notes,
        'tag': tag,
        'attachmentPath': attachmentPath,
        'currency': currency,
        'fxRate': fxRate,
      };

  factory Txn.fromMap(Map<String, Object?> map) => Txn(
        id: map['id'] as int?,
        date: map['date'] as String,
        type: transactionTypeFromString(map['type'] as String),
        accountId: (map['accountId'] as String?) ?? 'cash',
        toAccountId: map['toAccountId'] as String?,
        deletedAt: map['deletedAt'] as String?,
        cleared: (map['cleared'] as int? ?? 0) == 1,
        amount: (map['amount'] as num).toDouble(),
        origAmount: (map['origAmount'] as num?)?.toDouble(),
        notes: (map['notes'] as String?) ?? '',
        tag: (map['tag'] as String?) ?? '',
        attachmentPath: map['attachmentPath'] as String?,
        currency: map['currency'] as String?,
        fxRate: (map['fxRate'] as num?)?.toDouble(),
      );

  bool get isDeleted => deletedAt != null;
  DateTime get dateTime => DateTime.parse(date);
}
