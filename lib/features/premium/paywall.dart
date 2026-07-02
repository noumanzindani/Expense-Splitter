import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/billing/billing_providers.dart';

/// Returns true if AI features are unlocked. If the user isn't premium, presents
/// the paywall and returns whether they unlocked it (via purchase, restore, or
/// the debug override).
Future<bool> ensurePremium(BuildContext context, WidgetRef ref) async {
  if (ref.read(premiumProvider)) return true;
  final unlocked = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _PaywallSheet(),
  );
  return unlocked ?? false;
}

class _PaywallSheet extends ConsumerStatefulWidget {
  const _PaywallSheet();

  @override
  ConsumerState<_PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends ConsumerState<_PaywallSheet> {
  bool _busy = false;

  static const _features = [
    (Icons.receipt_long, 'Scan receipts', 'Snap a photo, get the expense filled in.'),
    (Icons.bolt, 'Natural-language entry', '"dinner 40 split with Sam" → done.'),
    (Icons.insights, 'Spending insights', 'See where the money goes and settle smarter.'),
    (Icons.sell, 'Auto-categorize', 'Every expense tagged automatically.'),
  ];

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    try {
      final ok = await ref.read(purchasesServiceProvider).purchasePremium();
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        _notify('Purchase not completed.');
        setState(() => _busy = false);
      }
    } catch (_) {
      if (mounted) {
        _notify('Purchase failed. Please try again.');
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      final ok = await ref.read(purchasesServiceProvider).restore();
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        _notify('No previous purchase found.');
        setState(() => _busy = false);
      }
    } catch (_) {
      if (mounted) {
        _notify('Could not restore purchases.');
        setState(() => _busy = false);
      }
    }
  }

  void _devUnlock() {
    ref.read(devPremiumOverrideProvider.notifier).set(true);
    Navigator.of(context).pop(true);
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Splitter Premium', style: theme.textTheme.headlineSmall),
              ],
            ),
            const SizedBox(height: 4),
            Text('Unlock the AI features and remove ads.',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            for (final (icon, title, subtitle) in _features)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 22, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleSmall),
                          Text(subtitle, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            if (_busy)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(),
                ),
              )
            else ...[
              FilledButton.icon(
                onPressed: _subscribe,
                icon: const Icon(Icons.workspace_premium),
                label: const Text('Subscribe'),
              ),
              TextButton(
                onPressed: _restore,
                child: const Text('Restore purchases'),
              ),
              // Debug-only shortcut so premium is testable without a real
              // purchase or a configured RevenueCat account.
              if (kDebugMode)
                TextButton.icon(
                  onPressed: _devUnlock,
                  icon: const Icon(Icons.lock_open, size: 18),
                  label: const Text('Simulate premium (dev)'),
                ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Maybe later'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
