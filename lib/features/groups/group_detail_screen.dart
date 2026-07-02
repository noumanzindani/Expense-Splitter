import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import '../../data/repositories/providers.dart';
import '../premium/paywall.dart';

/// A single group: its expenses and live balances, with actions to add
/// expenses/members and to settle up.
class GroupDetailScreen extends ConsumerWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupProvider(groupId)).asData?.value;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(group?.name ?? 'Group'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Expenses'), Tab(text: 'Balances')],
          ),
          actions: [
            IconButton(
              tooltip: 'AI insights',
              icon: const Icon(Icons.insights),
              onPressed: () => _openInsights(context, ref),
            ),
            PopupMenuButton<String>(
              onSelected: (value) => _onMenu(context, ref, value),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'member', child: Text('Add member')),
                PopupMenuItem(value: 'delete', child: Text('Delete group')),
              ],
            ),
          ],
        ),
        // Tab-aware primary action: "Add expense" on Expenses, "Settle up" on
        // Balances — so the two actions never collide at the bottom.
        floatingActionButton: Builder(
          builder: (tabContext) {
            final controller = DefaultTabController.of(tabContext);
            return AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final onBalances = controller.index == 1;
                return FloatingActionButton.extended(
                  onPressed: () => context.push(
                    '/group/$groupId/${onBalances ? 'settle' : 'add-expense'}',
                  ),
                  icon: Icon(
                      onBalances ? Icons.handshake_outlined : Icons.add),
                  label: Text(onBalances ? 'Settle up' : 'Add expense'),
                );
              },
            );
          },
        ),
        body: TabBarView(
          children: [
            _ExpensesTab(groupId: groupId),
            _BalancesTab(groupId: groupId),
          ],
        ),
      ),
    );
  }

  Future<void> _openInsights(BuildContext context, WidgetRef ref) async {
    final expenses =
        ref.read(groupExpensesProvider(groupId)).asData?.value ?? const [];
    if (expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Add some expenses first to get insights.')));
      return;
    }
    if (!await ensurePremium(context, ref)) return;
    if (!context.mounted) return;
    context.push('/group/$groupId/insights');
  }

  Future<void> _onMenu(
      BuildContext context, WidgetRef ref, String value) async {
    if (value == 'member') {
      await _addMemberDialog(context, ref);
    } else if (value == 'delete') {
      await _confirmDeleteGroup(context, ref);
    }
  }

  Future<void> _addMemberDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add member'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await ref.read(groupRepositoryProvider).addMember(groupId, name);
    }
  }

  Future<void> _confirmDeleteGroup(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete group?'),
        content: const Text(
            'This permanently deletes the group and all its expenses.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(groupRepositoryProvider).deleteGroup(groupId);
      if (context.mounted) context.pop();
    }
  }
}

class _ExpensesTab extends ConsumerWidget {
  const _ExpensesTab({required this.groupId});
  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(groupExpensesProvider(groupId));
    final names = ref.watch(memberNamesProvider(groupId));

    return expenses.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (list) {
        if (list.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No expenses yet. Tap “Add expense” to begin.',
                  textAlign: TextAlign.center),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.only(bottom: 88),
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final e = list[i];
            return Dismissible(
              key: ValueKey(e.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Theme.of(context).colorScheme.errorContainer,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.delete_outline),
              ),
              onDismissed: (_) async {
                await ref
                    .read(expenseRepositoryProvider)
                    .deleteExpense(e.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Deleted "${e.description}"')),
                  );
                }
              },
              child: ListTile(
                title: Text(e.description),
                subtitle: Text(
                  '${names[e.paidByMemberId] ?? '?'} paid • '
                  '${DateFormat.yMMMd().format(e.date)}'
                  '${e.category != null ? ' • ${e.category}' : ''}',
                ),
                trailing: Text(
                  Money.format(e.amountMinor, e.currencyCode),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _BalancesTab extends ConsumerWidget {
  const _BalancesTab({required this.groupId});
  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(netBalancesProvider(groupId));
    final names = ref.watch(memberNamesProvider(groupId));
    final currency =
        ref.watch(groupProvider(groupId)).asData?.value?.currencyCode ?? 'USD';
    final scheme = Theme.of(context).colorScheme;

    return balances.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (net) {
        final memberIds = names.keys.toList()
          ..sort((a, b) => names[a]!.compareTo(names[b]!));
        if (memberIds.isEmpty) {
          return const Center(child: Text('Add members to see balances.'));
        }
        // Bottom padding keeps the last row clear of the floating action button.
        return ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final id in memberIds)
              _BalanceRow(
                name: names[id]!,
                netMinor: net[id] ?? 0,
                currency: currency,
                scheme: scheme,
              ),
          ],
        );
      },
    );
  }
}

class _BalanceRow extends StatelessWidget {
  const _BalanceRow({
    required this.name,
    required this.netMinor,
    required this.currency,
    required this.scheme,
  });

  final String name;
  final int netMinor;
  final String currency;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (netMinor) {
      > 0 => ('gets back', Colors.green.shade700),
      < 0 => ('owes', scheme.error),
      _ => ('settled up', scheme.outline),
    };
    return ListTile(
      leading: CircleAvatar(child: Text(name.characters.first.toUpperCase())),
      title: Text(name),
      subtitle: Text(label),
      trailing: Text(
        netMinor == 0 ? '—' : Money.format(netMinor.abs(), currency),
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
