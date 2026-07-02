import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// App-wide configuration that isn't user data. The AI gateway base URL can be
/// overridden at build time with `--dart-define=AI_GATEWAY_URL=https://...`.
class AppConfig {
  const AppConfig._();

  static const _override = String.fromEnvironment('AI_GATEWAY_URL');

  /// Base URL of the Laravel AI gateway. Defaults to a local dev server; the
  /// Android emulator reaches the host machine at 10.0.2.2 rather than
  /// localhost, so we special-case it.
  static String get aiGatewayBaseUrl {
    if (_override.isNotEmpty) return _override;
    if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:8099';
    return 'http://localhost:8099';
  }

  /// RevenueCat public SDK key. Safe to ship in the app (unlike the server-side
  /// secret). Provide with `--dart-define=REVENUECAT_KEY=...`. When empty, the
  /// app runs with a no-op purchases service (dev premium toggle still works).
  static const revenueCatApiKey =
      String.fromEnvironment('REVENUECAT_KEY', defaultValue: '');

  static bool get purchasesConfigured => revenueCatApiKey.isNotEmpty;

  /// The RevenueCat entitlement identifier that unlocks premium.
  static const premiumEntitlementId = 'premium';

  /// Whether the app is running on a platform where AdMob is supported.
  static bool get adsSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);
}
