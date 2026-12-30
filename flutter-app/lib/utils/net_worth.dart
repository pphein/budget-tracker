import '../models/account.dart';
import '../models/asset.dart';
import '../models/debt.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';

class NetWorthResult {
  final double accountBalance;
  final double assetsValue;
  final double debtsRemaining;
  final double netWorth;
  const NetWorthResult({
    required this.accountBalance,
    required this.assetsValue,
    required this.debtsRemaining,
    required this.netWorth,
  });
}

double accountBalanceOf(String accountId, List<Txn> transactions) {
  var balance = 0.0;
  for (final t in transactions) {
    if (t.isDeleted) continue;
    if (t.type == TransactionType.transfer) {
      if (t.accountId == accountId) balance -= t.amount;
      if (t.toAccountId == accountId) balance += t.amount;
    } else if (t.accountId == accountId) {
      balance += t.type == TransactionType.income ? t.amount : -t.amount;
    }
  }
  return balance;
}

NetWorthResult calcNetWorth({
  required List<Account> accounts,
  required List<Txn> transactions,
  required List<Asset> assets,
  required List<Debt> debts,
  required double goldPriceMyanmarPerUnit,
}) {
  final accountBalance = accounts
      .where((a) => !a.archived)
      .fold<double>(0, (sum, a) => sum + accountBalanceOf(a.id, transactions));

  final assetsValue =
      assets.fold<double>(0, (sum, a) => sum + a.valueOf(goldPriceMyanmarPerUnit));

  final debtsRemaining = debts.fold<double>(0, (sum, d) => sum + d.remaining);

  return NetWorthResult(
    accountBalance: accountBalance,
    assetsValue: assetsValue,
    debtsRemaining: debtsRemaining,
    netWorth: accountBalance + assetsValue - debtsRemaining,
  );
}
