import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/repositories/providers.dart';

/// Shows the minimal set of payments that settles the group and lets the user
/// record each one as it happens.
class SettleUpScreen extends ConsumerWidget {
  const SettleUpScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = ref.watch(settleUpProvider(groupId));
    final names = ref.watch(memberNamesProvider(groupId));
    final currency =
        ref.watch(groupProvider(groupId)).asData?.value?.currencyCode ?? 'USD';

    return Scaffold(
      appBar: AppBar(title: const Text('Settle up')),
      body: suggestions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('🎉 Everyone is settled up.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final s = list[i];
              final from = names[s.fromId] ?? '?';
              final to = names[s.toId] ?? '?';
              return ListTile(
                leading: const Icon(Icons.arrow_forward),
                title: Text('$from pays $to'),
                subtitle: Text(Money.format(s.amountMinor, currency)),
                trailing: FilledButton.tonal(
                  onPressed: () async {
                    await ref.read(settlementRepositoryProvider).addSettlement(
                          groupId: groupId,
                          fromMemberId: s.fromId,
                          toMemberId: s.toId,
                          amountMinor: s.amountMinor,
                          date: DateTime.now(),
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(
                                'Recorded: $from → $to '
                                '${Money.format(s.amountMinor, currency)}')),
                      );
                    }
                  },
                  child: const Text('Mark paid'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
