import 'transaction_type.dart';

class TxnTemplate {
  final int? id;
  final TransactionType type;
  final String label;
  final String tag;
  final double amount;
  final String notes;
  final String? accountId;
  final String? toAccountId;

  const TxnTemplate({
    this.id,
    required this.type,
    required this.label,
    required this.tag,
    required this.amount,
    this.notes = '',
    this.accountId,
    this.toAccountId,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type.value,
        'label': label,
        'tag': tag,
        'amount': amount,
        'notes': notes,
        'accountId': accountId,
        'toAccountId': toAccountId,
      };

  factory TxnTemplate.fromMap(Map<String, Object?> map) => TxnTemplate(
        id: map['id'] as int?,
        type: transactionTypeFromString(map['type'] as String),
        label: map['label'] as String,
        tag: map['tag'] as String,
        amount: (map['amount'] as num).toDouble(),
        notes: (map['notes'] as String?) ?? '',
        accountId: map['accountId'] as String?,
        toAccountId: map['toAccountId'] as String?,
      );
}
