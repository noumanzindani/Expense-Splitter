import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import 'purchases_service.dart';

/// The purchases backend. RevenueCat when a key is configured; otherwise a
/// no-op service so the app still builds and runs (premium then comes solely
/// from the dev override).
final purchasesServiceProvider = Provider<PurchasesService>((ref) {
  if (!AppConfig.purchasesConfigured) return const NullPurchasesService();
  return RevenueCatPurchasesService(
    apiKey: AppConfig.revenueCatApiKey,
    entitlementId: AppConfig.premiumEntitlementId,
  );
});

/// Live premium entitlement from the store. Configures the SDK on first watch,
/// emits the current state, then follows store-side changes.
final premiumStatusProvider = StreamProvider<bool>((ref) async* {
  final service = ref.watch(purchasesServiceProvider);
  await service.configure();
  yield await service.isPremium();
  yield* service.premiumStream();
});

/// Debug-only override so premium can be toggled without a real purchase.
class DevPremiumOverride extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final devPremiumOverrideProvider =
    NotifierProvider<DevPremiumOverride, bool>(DevPremiumOverride.new);

/// The single source of truth the app reads for "is premium". True if either
/// the store reports an active entitlement or the dev override is on.
final premiumProvider = Provider<bool>((ref) {
  final devOverride = ref.watch(devPremiumOverrideProvider);
  final storePremium = ref.watch(premiumStatusProvider).asData?.value ?? false;
  return devOverride || storePremium;
});
