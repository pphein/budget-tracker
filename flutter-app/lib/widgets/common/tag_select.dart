import 'package:flutter/material.dart';

import '../../models/tag.dart';
import '../../models/transaction_type.dart';
import '../../utils/tag_colors.dart';

/// Bottom-sheet grid picker of color-coded tag chips, filtered to [type].
Future<Tag?> showTagSelect(
  BuildContext context, {
  required List<Tag> tags,
  required TransactionType type,
}) {
  final options = tags.where((t) => t.type == type).toList();
  return showModalBottomSheet<Tag>(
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
            Text('Select a category', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: options
                      .map((tag) => ActionChip(
                            avatar: CircleAvatar(
                              backgroundColor: colorForTagIndex(tag.colorIndex),
                              radius: 6,
                            ),
                            label: Text(tag.name),
                            onPressed: () => Navigator.of(context).pop(tag),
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
