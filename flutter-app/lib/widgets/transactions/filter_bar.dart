import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/tag.dart';
import '../../providers/filter_provider.dart';
import '../../utils/tag_colors.dart';
import 'txn_strings.dart';

/// Search box + multi-select tag filter trigger — equivalent to the original
/// app's search input and Filter.js, scoped to [tags] (already filtered to
/// the active income/expense type).
class TransactionFilterBar extends ConsumerStatefulWidget {
  final List<Tag> tags;
  final bool showSearch;
  final bool showTagFilter;
  const TransactionFilterBar({
    super.key,
    required this.tags,
    this.showSearch = true,
    this.showTagFilter = true,
  });

  @override
  ConsumerState<TransactionFilterBar> createState() => _TransactionFilterBarState();
}

class _TransactionFilterBarState extends ConsumerState<TransactionFilterBar> {
  late final TextEditingController _searchController =
      TextEditingController(text: ref.read(searchQueryProvider));

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showSearch && !widget.showTagFilter) return const SizedBox.shrink();

    // Keep the field in sync when the query is cleared from elsewhere
    // (e.g. the clear button) without clobbering the cursor mid-typing.
    ref.listen(searchQueryProvider, (prev, next) {
      if (next != _searchController.text) _searchController.text = next;
    });
    final selected = ref.watch(tagFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSearch)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, value, _) => TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: tt(ref, 'txn.search'),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () => ref.read(searchQueryProvider.notifier).state = '',
                        ),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
              ),
            ),
          ),
        if (widget.showTagFilter)
          OutlinedButton.icon(
            onPressed: () => _openTagFilterSheet(context),
            icon: const Icon(Icons.filter_list, size: 18),
            label: Text(
              selected.isEmpty ? tt(ref, 'txn.allCategories') : selected.join(', '),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }

  void _openTagFilterSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _TagFilterSheet(tags: widget.tags),
    );
  }
}

class _TagFilterSheet extends ConsumerWidget {
  final List<Tag> tags;
  const _TagFilterSheet({required this.tags});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(tagFilterProvider);

    void toggle(String name) {
      final next = {...selected};
      next.contains(name) ? next.remove(name) : next.add(name);
      ref.read(tagFilterProvider.notifier).state = next;
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tt(ref, 'txn.filterByCategory'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(tt(ref, 'txn.allCategories')),
                      selected: selected.isEmpty,
                      onSelected: (_) => ref.read(tagFilterProvider.notifier).state = {},
                    ),
                    ...tags.map((tag) {
                      final sel = selected.contains(tag.name);
                      return FilterChip(
                        avatar: CircleAvatar(radius: 6, backgroundColor: colorForTagIndex(tag.colorIndex)),
                        label: Text(tag.name),
                        selected: sel,
                        onSelected: (_) => toggle(tag.name),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(selected.isEmpty
                    ? tt(ref, 'txn.showAll')
                    : (selected.length == 1
                        ? tt(ref, 'txn.showOneCategory')
                        : tt(ref, 'txn.showNCategories', n: selected.length))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
