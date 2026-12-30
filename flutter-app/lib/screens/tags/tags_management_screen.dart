import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/tag.dart';
import '../../models/transaction_type.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../utils/tag_colors.dart';
import '../../widgets/common/toast.dart';

/// Local strings for copy that has no existing key in strings.dart. Keep
/// this map tiny and terse, matching the tone of the shared dictionary.
const Map<String, Map<String, String>> _kStrings = {
  'en': {
    'title': 'Manage Categories',
    'sync': 'Sync',
    'syncTooltip': 'Add any missing default categories',
    'syncDone': 'Default categories synced',
    'tab.transfer': 'Transfer',
    'noCategories': 'No {type} categories yet. Add one below.',
    'newCategoryHint': 'New {type} category',
    'duplicate': 'Category already exists',
  },
  'my': {
    'title': 'အမျိုးအစားများ စီမံရန်',
    'sync': 'Sync',
    'syncTooltip': 'ပျောက်နေသော မူရင်းအမျိုးအစားများ ထပ်ထည့်ရန်',
    'syncDone': 'မူရင်းအမျိုးအစားများ ထည့်သွင်းပြီးပါပြီ',
    'tab.transfer': 'ငွေလွှဲ',
    'noCategories': '{type} အမျိုးအစား မရှိသေးပါ။ အောက်တွင် ထည့်ပါ။',
    'newCategoryHint': '{type} အမျိုးအစားအသစ်',
    'duplicate': 'ဤအမည်ဖြင့် အမျိုးအစား ရှိပြီးသားဖြစ်သည်',
  },
};

String _tt(WidgetRef ref, String key, [Map<String, String>? vars]) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  var s = _kStrings[lang]?[key] ?? _kStrings['en']?[key] ?? key;
  if (vars != null) {
    for (final entry in vars.entries) {
      s = s.replaceAll('{${entry.key}}', entry.value);
    }
  }
  return s;
}

class TagsManagementScreen extends ConsumerStatefulWidget {
  const TagsManagementScreen({super.key});

  @override
  ConsumerState<TagsManagementScreen> createState() => _TagsManagementScreenState();
}

class _TagsManagementScreenState extends ConsumerState<TagsManagementScreen>
    with SingleTickerProviderStateMixin {
  static const _types = [TransactionType.income, TransactionType.expense, TransactionType.transfer];

  late final TabController _tabController;
  final TextEditingController _newNameController = TextEditingController();
  final TextEditingController _editNameController = TextEditingController();
  int _newColorIndex = 0;
  int? _editingId;
  int _editColorIndex = 0;
  String? _error;

  TransactionType get _currentType => _types[_tabController.index];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _types.length, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      setState(() {
        _error = null;
        _editingId = null;
        _newNameController.clear();
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _newNameController.dispose();
    _editNameController.dispose();
    super.dispose();
  }

  String _typeLabel(TransactionType type) {
    switch (type) {
      case TransactionType.income:
        return t(ref, 'tab.income');
      case TransactionType.expense:
        return t(ref, 'tab.expense');
      case TransactionType.transfer:
        return _tt(ref, 'tab.transfer');
    }
  }

  Future<void> _handleAdd(List<Tag> allTags, TransactionType type) async {
    final name = _newNameController.text.trim();
    if (name.isEmpty) return;
    final isDuplicate = allTags.any(
      (tag) => tag.type == type && tag.name.toLowerCase() == name.toLowerCase(),
    );
    if (isDuplicate) {
      setState(() => _error = _tt(ref, 'duplicate'));
      return;
    }
    setState(() => _error = null);
    await ref.read(tagsProvider.notifier).add(
          Tag(name: name, type: type, colorIndex: _newColorIndex),
        );
    if (!mounted) return;
    _newNameController.clear();
    setState(() => _newColorIndex = (allTags.length + 1) % tagColors.length);
  }

  void _startEdit(Tag tag) {
    setState(() {
      _editingId = tag.id;
      _editNameController.text = tag.name;
      _editColorIndex = tag.colorIndex;
      _error = null;
    });
  }

  Future<void> _saveEdit(Tag tag, List<Tag> allTags) async {
    final name = _editNameController.text.trim();
    if (name.isEmpty) return;
    final isDuplicate = allTags.any(
      (other) =>
          other.type == tag.type &&
          other.id != tag.id &&
          other.name.toLowerCase() == name.toLowerCase(),
    );
    if (isDuplicate) {
      setState(() => _error = _tt(ref, 'duplicate'));
      return;
    }
    setState(() => _error = null);
    final id = tag.id;
    if (id == null) return;
    await ref.read(tagsProvider.notifier).edit(id, name: name, colorIndex: _editColorIndex);
    if (!mounted) return;
    setState(() => _editingId = null);
  }

  // Web deletes immediately on tap, no confirmation (TagsManagementModal.js).
  Future<void> _delete(Tag tag) async {
    final id = tag.id;
    if (id == null) return;
    await ref.read(tagsProvider.notifier).delete(id);
  }

  Future<void> _sync() async {
    await ref.read(tagsProvider.notifier).syncDefaults();
    if (!mounted) return;
    showToast(context, _tt(ref, 'syncDone'));
  }

  @override
  Widget build(BuildContext context) {
    final tagsAsync = ref.watch(tagsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_tt(ref, 'title')),
        actions: [
          IconButton(
            tooltip: _tt(ref, 'syncTooltip'),
            icon: const Icon(Icons.sync),
            onPressed: _sync,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: _types.map((type) => Tab(text: _typeLabel(type))).toList(),
        ),
      ),
      body: tagsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (allTags) => AnimatedBuilder(
          animation: _tabController,
          builder: (context, _) {
            final type = _currentType;
            final typeTags = allTags.where((tag) => tag.type == type).toList();
            return Column(
              children: [
                Expanded(
                  child: typeTags.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _tt(ref, 'noCategories', {'type': _typeLabel(type).toLowerCase()}),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: Theme.of(context).colorScheme.outline),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: typeTags.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final tag = typeTags[index];
                            return _TagRow(
                              tag: tag,
                              isEditing: _editingId == tag.id,
                              editNameController: _editNameController,
                              editColorIndex: _editColorIndex,
                              onStartEdit: () => _startEdit(tag),
                              onCancelEdit: () => setState(() => _editingId = null),
                              onSaveEdit: () => _saveEdit(tag, allTags),
                              onEditColorChange: (i) => setState(() => _editColorIndex = i),
                              onDelete: () => _delete(tag),
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_error != null) ...[
                          Text(
                            _error!,
                            style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                        ],
                        _ColorSwatchPicker(
                          value: _newColorIndex,
                          onChanged: (i) => setState(() => _newColorIndex = i),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _newNameController,
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                  hintText:
                                      _tt(ref, 'newCategoryHint', {'type': _typeLabel(type).toLowerCase()}),
                                ),
                                onChanged: (_) {
                                  if (_error != null) setState(() => _error = null);
                                },
                                onSubmitted: (_) => _handleAdd(allTags, type),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => _handleAdd(allTags, type),
                              child: Text(t(ref, 'common.add')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TagRow extends ConsumerWidget {
  final Tag tag;
  final bool isEditing;
  final TextEditingController editNameController;
  final int editColorIndex;
  final VoidCallback onStartEdit;
  final VoidCallback onCancelEdit;
  final VoidCallback onSaveEdit;
  final ValueChanged<int> onEditColorChange;
  final VoidCallback onDelete;

  const _TagRow({
    required this.tag,
    required this.isEditing,
    required this.editNameController,
    required this.editColorIndex,
    required this.onStartEdit,
    required this.onCancelEdit,
    required this.onSaveEdit,
    required this.onEditColorChange,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = colorForTagIndex(isEditing ? editColorIndex : tag.colorIndex);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: isEditing
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: editNameController,
                        autofocus: true,
                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                        onSubmitted: (_) => onSaveEdit(),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.check, color: scheme.primary),
                      onPressed: onSaveEdit,
                      tooltip: t(ref, 'common.save'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: onCancelEdit,
                      tooltip: t(ref, 'common.cancel'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _ColorSwatchPicker(value: editColorIndex, onChanged: onEditColorChange),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tag.name,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onStartEdit,
                  tooltip: t(ref, 'common.edit'),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                  onPressed: onDelete,
                  tooltip: t(ref, 'common.delete'),
                ),
              ],
            ),
    );
  }
}

class _ColorSwatchPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const _ColorSwatchPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final selectedRing = Theme.of(context).colorScheme.primary;
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: List.generate(tagColors.length, (i) {
        final selected = value == i;
        return GestureDetector(
          onTap: () => onChanged(i),
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: tagColors[i],
              shape: BoxShape.circle,
              border: selected ? Border.all(color: selectedRing, width: 2.5) : null,
            ),
            child: selected
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : null,
          ),
        );
      }),
    );
  }
}
