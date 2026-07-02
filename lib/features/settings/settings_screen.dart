import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/billing/billing_providers.dart';
import '../../data/db/database_provider.dart';
import '../premium/paywall.dart';

/// App settings: premium status, data deletion, and about. Deliberately small —
/// there are no accounts to manage.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final premium = ref.watch(premiumProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader('Premium'),
          if (premium)
            const ListTile(
              leading: Icon(Icons.workspace_premium),
              title: Text('Premium active'),
              subtitle: Text('AI features unlocked and ads removed.'),
            )
          else
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('Upgrade to Premium'),
              subtitle: const Text('Unlock AI features and remove ads.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ensurePremium(context, ref),
            ),
          const Divider(),
          const _SectionHeader('Data'),
          ListTile(
            leading: Icon(Icons.delete_forever,
                color: Theme.of(context).colorScheme.error),
            title: const Text('Delete all data'),
            subtitle: const Text(
                'Erase all groups, expenses and settlements from this device.'),
            onTap: () => _confirmDeleteAll(context, ref),
          ),
          const Divider(),
          const _SectionHeader('About'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('AI Expense Splitter'),
            subtitle: Text(
                'Your expenses stay on this device. AI features run through a '
                'secure gateway and send only what each feature needs — never '
                'your full history.'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text(
            'This permanently erases every group, expense and settlement on '
            'this device. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(databaseProvider).wipeAllData();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All data deleted.')),
      );
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 0.8,
            ),
      ),
    );
  }
}
