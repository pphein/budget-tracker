enum TransactionType { income, expense, transfer }

TransactionType transactionTypeFromString(String value) {
  switch (value) {
    case 'income':
      return TransactionType.income;
    case 'transfer':
      return TransactionType.transfer;
    case 'expense':
    default:
      return TransactionType.expense;
  }
}

extension TransactionTypeX on TransactionType {
  String get value => switch (this) {
        TransactionType.income => 'income',
        TransactionType.expense => 'expense',
        TransactionType.transfer => 'transfer',
      };
}
