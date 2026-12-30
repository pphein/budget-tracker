import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/account.dart';
import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/repo_providers.dart';
import '../../providers/tags_provider.dart';
import '../../providers/transactions_provider.dart';

const _uuid = Uuid();

class QrApplyResult {
  final int tagsAdded;
  final int accountsAdded;
  final int limitsAdded;
  const QrApplyResult({
    required this.tagsAdded,
    required this.accountsAdded,
    required this.limitsAdded,
  });

  int get total => tagsAdded + accountsAdded + limitsAdded;
}

/// Applies a "setup" QR/text payload (see utils/qr_share.dart's
/// `buildConfigPayload`) — merges tags, accounts, and budget limits by name,
/// never overwriting anything that already exists locally. Transactions are
/// out of scope by design (see this feature's QR screens).
Future<QrApplyResult> applyConfigPayload(WidgetRef ref, Map<String, Object?> payload) async {
  final existingTags = await ref.read(tagsRepositoryProvider).getAll();
  final existingTagNames = existingTags.map((t) => t.name.toLowerCase()).toSet();
  var tagsAdded = 0;
  for (final raw in (payload['tags'] as List? ?? const [])) {
    if (raw is! Map) continue;
    final name = raw['name'] as String?;
    if (name == null || name.trim().isEmpty) continue;
    if (existingTagNames.contains(name.toLowerCase())) continue;
    await ref.read(tagsRepositoryProvider).add(Tag(
          name: name,
          type: transactionTypeFromString((raw['type'] as String?) ?? 'expense'),
          colorIndex: (raw['colorIndex'] as num?)?.toInt() ?? 0,
        ));
    existingTagNames.add(name.toLowerCase());
    tagsAdded++;
  }

  final existingAccounts = await ref.read(accountsRepositoryProvider).getAll();
  final existingAccountNames = existingAccounts.map((a) => a.name.toLowerCase()).toSet();
  var accountsAdded = 0;
  for (final raw in (payload['accounts'] as List? ?? const [])) {
    if (raw is! Map) continue;
    final name = raw['name'] as String?;
    if (name == null || name.trim().isEmpty) continue;
    if (existingAccountNames.contains(name.toLowerCase())) continue;
    await ref.read(accountsRepositoryProvider).add(Account(
          id: _uuid.v4(),
          name: name,
          colorIndex: (raw['colorIndex'] as num?)?.toInt() ?? 0,
        ));
    existingAccountNames.add(name.toLowerCase());
    accountsAdded++;
  }

  final existingLimits = await ref.read(budgetRepositoryProvider).getLimits();
  var limitsAdded = 0;
  final incomingLimits = payload['budgetLimits'];
  if (incomingLimits is Map) {
    for (final entry in incomingLimits.entries) {
      final tagName = entry.key as String;
      if (existingLimits.containsKey(tagName)) continue;
      final amount = entry.value;
      if (amount is! num) continue;
      await ref.read(budgetRepositoryProvider).setLimit(tagName, amount.toDouble());
      limitsAdded++;
    }
  }

  if (tagsAdded > 0) await ref.read(tagsProvider.notifier).reload();
  if (accountsAdded > 0) await ref.read(accountsProvider.notifier).reload();
  if (limitsAdded > 0) ref.invalidate(budgetLimitsProvider);

  return QrApplyResult(tagsAdded: tagsAdded, accountsAdded: accountsAdded, limitsAdded: limitsAdded);
}

/// Applies a transactions QR/text payload (see utils/qr_share.dart's
/// `buildTxnPayload`) — adds each listed transaction to the recipient's own
/// list. Matches web's `applyTxnsQrPayload` (src/utils/qrShare.js:70-87)
/// exactly: tags are NOT auto-created/validated against the recipient's
/// existing tag list, the incoming tag string is just stored as-is (same as
/// how any other transaction's `tag` field is a free string, not a foreign
/// key, in this app's data model).
Future<int> applyTxnPayload(WidgetRef ref, Map<String, Object?> payload) async {
  final rows = payload['tx'] as List? ?? const [];
  var count = 0;
  for (final raw in rows) {
    if (raw is! Map) continue;
    final typeCode = raw['t'] as String?;
    final tag = raw['g'] as String?;
    final amount = raw['a'];
    final date = raw['d'] as String?;
    if (tag == null || amount is! num || date == null) continue;
    await ref.read(transactionsProvider.notifier).add(Txn(
          date: date,
          type: typeCode == 'i' ? TransactionType.income : TransactionType.expense,
          tag: tag,
          amount: amount.toDouble(),
          notes: (raw['n'] as String?) ?? '',
          currency: raw['c'] as String?,
          origAmount: (raw['o'] as num?)?.toDouble(),
        ));
    count++;
  }
  return count;
}
