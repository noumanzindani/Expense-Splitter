import '../remote/ai_exceptions.dart';
import '../remote/ai_gateway_client.dart';
import '../remote/ai_models.dart';
import 'entitlement_repository.dart';

/// The app-facing entry point for AI features. Injects the entitlement token on
/// every call and transparently re-verifies + retries once on a 401 (stale
/// token). All financial data stays on-device; only the minimum needed for each
/// feature is sent.
class AiRepository {
  AiRepository(this._gateway, this._entitlement);

  final AiGateway _gateway;
  final EntitlementRepository _entitlement;

  Future<String> categorize({
    required String description,
    String? amount,
    required String currency,
  }) {
    return _withAuth((token) => _gateway.categorize(
          token: token,
          description: description,
          amount: amount,
          currency: currency,
        ));
  }

  Future<ParsedExpense> parseExpense({
    required String text,
    required List<String> members,
    required String currency,
  }) {
    return _withAuth((token) => _gateway.parseExpense(
          token: token,
          text: text,
          members: members,
          currency: currency,
        ));
  }

  Future<SpendingInsights> insights(Map<String, dynamic> summary) {
    return _withAuth((token) => _gateway.insights(token: token, summary: summary));
  }

  Future<ReceiptScan> scanReceipt({
    required List<int> imageBytes,
    required String filename,
    required String mediaType,
  }) {
    return _withAuth((token) => _gateway.scanReceipt(
          token: token,
          imageBytes: imageBytes,
          filename: filename,
          mediaType: mediaType,
        ));
  }

  /// Ensures a token, runs [call], and on a 401 refreshes the token once and
  /// retries. Any other [AiException] propagates to the caller.
  Future<T> _withAuth<T>(Future<T> Function(String token) call) async {
    final token = await _entitlement.ensureToken();
    try {
      return await call(token);
    } on AiException catch (e) {
      if (!e.isAuthError) rethrow;
      _entitlement.clear();
      final fresh = await _entitlement.ensureToken(forceRefresh: true);
      return await call(fresh);
    }
  }
}
