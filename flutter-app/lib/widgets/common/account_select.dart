import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../utils/tag_colors.dart';

/// Bottom-sheet grid picker of accounts (non-archived by default).
Future<Account?> showAccountSelect(
  BuildContext context, {
  required List<Account> accounts,
  bool includeArchived = false,
}) {
  final options = includeArchived ? accounts : accounts.where((a) => !a.archived).toList();
  return showModalBottomSheet<Account>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Select account', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: options
                      .map((acct) => ActionChip(
                            avatar: CircleAvatar(
                              backgroundColor: colorForTagIndex(acct.colorIndex),
                              radius: 6,
                            ),
                            label: Text(acct.name),
                            onPressed: () => Navigator.of(context).pop(acct),
                          ))
                      .toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
