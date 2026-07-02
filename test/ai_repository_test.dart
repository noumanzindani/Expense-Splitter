import 'package:expense_splitter/data/remote/ai_exceptions.dart';
import 'package:expense_splitter/data/remote/ai_gateway_client.dart';
import 'package:expense_splitter/data/remote/ai_models.dart';
import 'package:expense_splitter/data/repositories/ai_repository.dart';
import 'package:expense_splitter/data/repositories/entitlement_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// A programmable fake gateway: control the entitlement result and make
/// `categorize` fail a configurable number of times with a given status before
/// succeeding.
class FakeGateway implements AiGateway {
  FakeGateway({required this.entitlement});

  EntitlementResult entitlement;
  int verifyCalls = 0;
  int categorizeCalls = 0;
  final List<String> tokensSeen = [];

  int failTimes = 0;
  int failStatus = 401;

  @override
  Future<EntitlementResult> verifyEntitlement(String appUserId) async {
    verifyCalls++;
    return entitlement;
  }

  @override
  Future<String> categorize({
    required String token,
    required String description,
    String? amount,
    required String currency,
  }) async {
    categorizeCalls++;
    tokensSeen.add(token);
    if (categorizeCalls <= failTimes) {
      throw AiException('fail', statusCode: failStatus);
    }
    return 'Food & Drink';
  }

  @override
  Future<ParsedExpense> parseExpense({
    required String token,
    required String text,
    required List<String> members,
    required String currency,
  }) =>
      throw UnimplementedError();

  @override
  Future<SpendingInsights> insights({
    required String token,
    required Map<String, dynamic> summary,
  }) =>
      throw UnimplementedError();

  @override
  Future<ReceiptScan> scanReceipt({
    required String token,
    required List<int> imageBytes,
    required String filename,
    required String mediaType,
  }) =>
      throw UnimplementedError();
}

EntitlementResult _premium(String token) => EntitlementResult(
      premium: true,
      token: token,
      expiresAt: DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
    );

void main() {
  test('happy path: verifies once, then categorizes', () async {
    final gw = FakeGateway(entitlement: _premium('tok-1'));
    final repo = AiRepository(gw, EntitlementRepository(gw, appUserId: 'u'));

    final category = await repo.categorize(description: 'Coffee', currency: 'USD');

    expect(category, 'Food & Drink');
    expect(gw.verifyCalls, 1);
    expect(gw.categorizeCalls, 1);
  });

  test('caches the token across calls (no re-verify)', () async {
    final gw = FakeGateway(entitlement: _premium('tok-1'));
    final repo = AiRepository(gw, EntitlementRepository(gw, appUserId: 'u'));

    await repo.categorize(description: 'A', currency: 'USD');
    await repo.categorize(description: 'B', currency: 'USD');

    expect(gw.verifyCalls, 1); // token reused
    expect(gw.categorizeCalls, 2);
  });

  test('on 401 it re-verifies and retries once, then succeeds', () async {
    final gw = FakeGateway(entitlement: _premium('tok-1'))
      ..failTimes = 1
      ..failStatus = 401;
    final repo = AiRepository(gw, EntitlementRepository(gw, appUserId: 'u'));

    final category = await repo.categorize(description: 'Coffee', currency: 'USD');

    expect(category, 'Food & Drink');
    expect(gw.verifyCalls, 2); // initial + forced refresh
    expect(gw.categorizeCalls, 2); // failed once, retried once
  });

  test('a non-401 error propagates without retry', () async {
    final gw = FakeGateway(entitlement: _premium('tok-1'))
      ..failTimes = 1
      ..failStatus = 503;
    final repo = AiRepository(gw, EntitlementRepository(gw, appUserId: 'u'));

    await expectLater(
      repo.categorize(description: 'Coffee', currency: 'USD'),
      throwsA(isA<AiException>().having((e) => e.statusCode, 'status', 503)),
    );
    expect(gw.categorizeCalls, 1); // no retry
  });

  test('no premium yields a 402 before any AI call', () async {
    final gw = FakeGateway(
      entitlement: const EntitlementResult(premium: false, token: null, expiresAt: null),
    );
    final repo = AiRepository(gw, EntitlementRepository(gw, appUserId: 'u'));

    await expectLater(
      repo.categorize(description: 'Coffee', currency: 'USD'),
      throwsA(isA<AiException>().having((e) => e.isPaymentRequired, 'payment', true)),
    );
    expect(gw.categorizeCalls, 0);
  });
}
