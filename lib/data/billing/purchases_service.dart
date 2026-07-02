import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:purchases_flutter/purchases_flutter.dart';

/// Isolates all in-app-purchase logic behind one interface so the rest of the
/// app never imports RevenueCat directly — it can be swapped for
/// `in_app_purchase` + custom validation later with no changes above this layer.
abstract interface class PurchasesService {
  /// Initializes the SDK. Safe to call more than once.
  Future<void> configure();

  /// The store's app-user id, sent to the gateway so its server-side receipt
  /// validation checks the same subscriber. Null when unavailable.
  Future<String?> currentAppUserId();

  Future<bool> isPremium();

  /// Emits whenever the premium entitlement changes.
  Stream<bool> premiumStream();

  /// Attempts to buy the premium subscription. Returns true if the user is
  /// premium afterward. Returns false on user cancellation.
  Future<bool> purchasePremium();

  /// Restores prior purchases. Returns whether premium is now active.
  Future<bool> restore();
}

/// RevenueCat-backed implementation.
class RevenueCatPurchasesService implements PurchasesService {
  RevenueCatPurchasesService({
    required this.apiKey,
    this.entitlementId = 'premium',
  });

  final String apiKey;
  final String entitlementId;

  final _premium = StreamController<bool>.broadcast();
  bool _configured = false;

  @override
  Future<void> configure() async {
    if (_configured) return;
    await Purchases.configure(PurchasesConfiguration(apiKey));
    Purchases.addCustomerInfoUpdateListener(
      (info) => _premium.add(_hasPremium(info)),
    );
    _configured = true;
    _premium.add(await isPremium());
  }

  bool _hasPremium(CustomerInfo info) =>
      info.entitlements.active.containsKey(entitlementId);

  @override
  Future<String?> currentAppUserId() async => Purchases.appUserID;

  @override
  Future<bool> isPremium() async => _hasPremium(await Purchases.getCustomerInfo());

  @override
  Stream<bool> premiumStream() => _premium.stream;

  @override
  Future<bool> purchasePremium() async {
    try {
      final offerings = await Purchases.getOfferings();
      final packages = offerings.current?.availablePackages ?? const [];
      if (packages.isEmpty) return false;
      final result = await Purchases.purchase(PurchaseParams.package(packages.first));
      return _hasPremium(result.customerInfo);
    } on PlatformException catch (e) {
      // User cancellation is not an error; anything else, treat as "not bought".
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code != PurchasesErrorCode.purchaseCancelledError) {
        // Surfacing detail isn't useful to the user here; caller shows a generic
        // "not completed" message.
      }
      return false;
    }
  }

  @override
  Future<bool> restore() async {
    final premium = _hasPremium(await Purchases.restorePurchases());
    _premium.add(premium);
    return premium;
  }
}

/// No-op implementation used when no RevenueCat key is configured, so the app
/// builds and runs without an account. Premium is driven solely by the dev
/// override in this mode.
class NullPurchasesService implements PurchasesService {
  const NullPurchasesService();

  @override
  Future<void> configure() async {}

  @override
  Future<String?> currentAppUserId() async => null;

  @override
  Future<bool> isPremium() async => false;

  @override
  Stream<bool> premiumStream() => Stream.value(false);

  @override
  Future<bool> purchasePremium() async => false;

  @override
  Future<bool> restore() async => false;
}
