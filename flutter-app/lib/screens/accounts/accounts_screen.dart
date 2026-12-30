import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/transaction.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../utils/tag_colors.dart';
import '../../widgets/common/skeleton_rows.dart';

/// Small set of strings not already present in strings.dart. Kept local per
/// the shared-file boundary — same terse en/my shape as strings.dart's tr().
const Map<String, Map<String, String>> _local = {
  'en': {
    'accounts.color': 'Color',
    'accounts.archiveHint': 'Has transactions — archived instead of deleted',
    'accounts.unarchive': 'Unarchive',
    'accounts.empty': 'No accounts yet',
  },
  'my': {
    'accounts.color': 'အရောင်',
    'accounts.archiveHint': 'ငွေစာရင်းရှိနေသဖြင့် သိမ်းဆည်းထားမည်',
    'accounts.unarchive': 'ပြန်သုံးမည်',
    'accounts.empty': 'အကောင့်များမရှိသေးပါ',
  },
};

String _tl(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _local[lang]?[key] ?? _local['en']![key] ?? key;
}

class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  final _nameController = TextEditingController();
  int? _colorIndex;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleAdd(List<Account> accounts) async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);
    final colorIndex = _colorIndex ?? (accounts.length % tagColors.length);
    final account = Account(id: const Uuid().v4(), name: name, colorIndex: colorIndex);
    await ref.read(accountsProvider.notifier).add(account);
    if (!mounted) return;
    _nameController.clear();
    setState(() {
      _colorIndex = null;
      _saving = false;
    });
  }

  // Matches web's `inUse` (AccountsModal.js:20) — only checks `accountId`, not
  // `toAccountId`, so a transfer target alone doesn't block a hard delete.
  bool _inUse(String id, List<Txn> txns) {
    for (final tx in txns) {
      if (tx.accountId == id) return true;
    }
    return false;
  }

  // Web deletes/archives immediately on tap — no confirmation, no toast
  // (AccountsModal.js has no confirm dialog and no toast for these actions).
  Future<void> _handleArchive(Account account) async {
    await ref.read(accountsProvider.notifier).setArchived(account.id, true);
  }

  Future<void> _handleUnarchive(Account account) async {
    await ref.read(accountsProvider.notifier).setArchived(account.id, false);
  }

  Future<void> _handleDelete(Account account) async {
    await ref.read(accountsProvider.notifier).delete(account.id);
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsProvider);
    final txnsAsync = ref.watch(transactionsProvider);
    final txns = txnsAsync.valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(t(ref, 'accounts.title'))),
      body: accountsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: SkeletonRows(),
        ),
        error: (e, _) => Center(child: Text('$e')),
        data: (accounts) {
          final active = accounts.where((a) => !a.archived).toList();
          final archived = accounts.where((a) => a.archived).toList();
          final effectiveColorIndex = _colorIndex ?? (accounts.length % tagColors.length);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(ref, 'accounts.newAccount'),
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: Theme.of(context).colorScheme.outline),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _nameController,
                              decoration: InputDecoration(
                                hintText: t(ref, 'accounts.namePlaceholder'),
                                isDense: true,
                                border: const OutlineInputBorder(),
                              ),
                              onSubmitted: (_) => _handleAdd(accounts),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _saving ? null : () => _handleAdd(accounts),
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(t(ref, 'common.add')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _tl(ref, 'accounts.color'),
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: Theme.of(context).colorScheme.outline),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(tagColors.length, (i) {
                          final selected = i == effectiveColorIndex;
                          return GestureDetector(
                            onTap: () => setState(() => _colorIndex = i),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: colorForTagIndex(i),
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: Theme.of(context).colorScheme.onSurface,
                                        width: 2,
                                      )
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (active.isEmpty && archived.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(_tl(ref, 'accounts.empty'))),
                ),
              ...active.map((a) => _AccountTile(
                    account: a,
                    inUse: _inUse(a.id, txns),
                    onArchive: () => _handleArchive(a),
                    onDelete: () => _handleDelete(a),
                  )),
              if (archived.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  t(ref, 'accounts.archived'),
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.outline),
                ),
                const SizedBox(height: 6),
                ...archived.map((a) => _AccountTile(
                      account: a,
                      archivedRow: true,
                      onUnarchive: () => _handleUnarchive(a),
                    )),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AccountTile extends ConsumerWidget {
  final Account account;
  final bool inUse;
  final bool archivedRow;
  final VoidCallback? onArchive;
  final VoidCallback? onDelete;
  final VoidCallback? onUnarchive;

  const _AccountTile({
    required this.account,
    this.inUse = false,
    this.archivedRow = false,
    this.onArchive,
    this.onDelete,
    this.onUnarchive,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDefault = account.isCash;
    return Opacity(
      opacity: archivedRow ? 0.6 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          leading: CircleAvatar(
            radius: 7,
            backgroundColor: colorForTagIndex(account.colorIndex),
          ),
          title: Text(account.name),
          trailing: isDefault
              ? null
              : archivedRow
                  ? IconButton(
                      tooltip: _tl(ref, 'accounts.unarchive'),
                      icon: const Icon(Icons.unarchive_outlined),
                      onPressed: onUnarchive,
                    )
                  : inUse
                      ? IconButton(
                          tooltip: _tl(ref, 'accounts.archiveHint'),
                          icon: const Icon(Icons.archive_outlined),
                          onPressed: onArchive,
                        )
                      : IconButton(
                          tooltip: t(ref, 'common.delete'),
                          icon: Icon(Icons.delete_outline,
                              color: Theme.of(context).colorScheme.error),
                          onPressed: onDelete,
                        ),
        ),
      ),
    );
  }
}
