import 'dart:async';

import 'package:expense_splitter/data/billing/billing_providers.dart';
import 'package:expense_splitter/data/billing/purchases_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fake purchases backend we can flip at will.
class FakePurchases implements PurchasesService {
  FakePurchases({this.premium = false});

  bool premium;
  final _controller = StreamController<bool>.broadcast();

  @override
  Future<void> configure() async {}

  @override
  Future<String?> currentAppUserId() async => 'fake-user';

  @override
  Future<bool> isPremium() async => premium;

  @override
  Stream<bool> premiumStream() => _controller.stream;

  @override
  Future<bool> purchasePremium() async {
    premium = true;
    _controller.add(true);
    return true;
  }

  @override
  Future<bool> restore() async {
    _controller.add(premium);
    return premium;
  }
}

ProviderContainer _containerWith(FakePurchases fake) {
  final container = ProviderContainer(
    overrides: [purchasesServiceProvider.overrideWithValue(fake)],
  );
  addTearDown(container.dispose);
  return container;
}

/// Reads [premiumProvider] after keeping it (and the async stream provider it
/// depends on) alive long enough for the first entitlement value to arrive.
Future<bool> _settledPremium(ProviderContainer container) async {
  final sub = container.listen(premiumProvider, (_, _) {});
  addTearDown(sub.close);
  await pumpEventQueue();
  return container.read(premiumProvider);
}

void main() {
  test('premium is false when the store says no and no dev override', () async {
    final container = _containerWith(FakePurchases(premium: false));
    expect(await _settledPremium(container), isFalse);
  });

  test('the dev override unlocks premium on its own', () async {
    final container = _containerWith(FakePurchases(premium: false));
    await _settledPremium(container);

    container.read(devPremiumOverrideProvider.notifier).set(true);

    expect(container.read(premiumProvider), isTrue);
  });

  test('a store entitlement unlocks premium', () async {
    final container = _containerWith(FakePurchases(premium: true));
    expect(await _settledPremium(container), isTrue);
  });

  test('the entitlement app-user id comes from the purchases service', () async {
    final container = _containerWith(FakePurchases());
    final appUserId =
        await container.read(purchasesServiceProvider).currentAppUserId();

    expect(appUserId, 'fake-user');
  });
}
