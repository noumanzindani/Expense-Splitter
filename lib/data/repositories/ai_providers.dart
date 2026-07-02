import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../billing/billing_providers.dart';
import '../remote/ai_gateway_client.dart';
import 'ai_repository.dart';
import 'entitlement_repository.dart';

final aiGatewayProvider = Provider<AiGateway>(
  (ref) => AiGatewayClient(baseUrl: AppConfig.aiGatewayBaseUrl),
);

final entitlementRepositoryProvider = Provider<EntitlementRepository>((ref) {
  final purchases = ref.watch(purchasesServiceProvider);
  return EntitlementRepository(
    ref.watch(aiGatewayProvider),
    // Send the store's app-user id so the gateway's server-side receipt check
    // validates the same subscriber the purchase SDK knows about.
    appUserIdResolver: purchases.currentAppUserId,
  );
});

final aiRepositoryProvider = Provider<AiRepository>(
  (ref) => AiRepository(
    ref.watch(aiGatewayProvider),
    ref.watch(entitlementRepositoryProvider),
  ),
);
