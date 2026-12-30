import 'dart:convert';

import '../models/account.dart';
import '../models/tag.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';

const int kQrMaxBytes = 2000;

/// "Setup" payload: tags/accounts/budget limits, merge-by-name-on-import
/// (never overwrites existing). No `kind` field distinguishes it from the
/// transactions payload below.
Map<String, Object?> buildConfigPayload({
  required List<Tag> tags,
  required List<Account> accounts,
  required Map<String, double> budgetLimits,
}) {
  return {
    'v': 1,
    'tags': tags.map((t) => {'name': t.name, 'type': t.type.value, 'colorIndex': t.colorIndex}).toList(),
    'accounts': accounts
        .where((a) => !a.archived)
        .map((a) => {'name': a.name, 'colorIndex': a.colorIndex})
        .toList(),
    'budgetLimits': budgetLimits,
  };
}

/// Transaction payload uses compact single-letter keys to fit the QR size
/// cap; deliberately excludes attachment/accountId/cleared/fxRate as
/// sender-local or too large.
Map<String, Object?> buildTxnPayload(List<Txn> transactions) {
  return {
    'kind': 'txns',
    'v': 1,
    'tx': transactions
        .map((t) => {
              't': t.type == TransactionType.income ? 'i' : 'e',
              'g': t.tag,
              'a': t.amount,
              'd': t.date.substring(0, 10),
              if (t.notes.isNotEmpty) 'n': t.notes,
              if (t.currency != null) 'c': t.currency,
              if (t.origAmount != null) 'o': t.origAmount,
            })
        .toList(),
  };
}

String encodePayload(Map<String, Object?> payload) => jsonEncode(payload);

bool fitsInQr(Map<String, Object?> payload) =>
    utf8.encode(encodePayload(payload)).length <= kQrMaxBytes;

bool isTxnPayload(Map<String, Object?> payload) => payload['kind'] == 'txns';
