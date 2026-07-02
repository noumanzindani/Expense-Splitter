import 'package:uuid/uuid.dart';

import '../remote/ai_exceptions.dart';
import '../remote/ai_gateway_client.dart';

/// Manages the short-lived entitlement JWT that authorizes AI calls. The token
/// IS the credential (there are no accounts): we exchange an app-user id for it
/// and cache it until shortly before it expires.
class EntitlementRepository {
  EntitlementRepository(
    this._gateway, {
    Future<String?> Function()? appUserIdResolver,
    String? appUserId,
  })  : _appUserIdResolver = appUserIdResolver,
        _fixedAppUserId = appUserId;

  final AiGateway _gateway;

  /// Resolves the store's app-user id (RevenueCat) at call time; may be null
  /// before the SDK is configured, in which case we fall back to a random id.
  final Future<String?> Function()? _appUserIdResolver;

  /// Test/override hook: a fixed app-user id that skips resolution.
  final String? _fixedAppUserId;

  String? _cachedAppUserId;
  String? _token;
  int? _expiresAt; // unix seconds

  /// The id sent to the gateway: an explicit override, else the resolved store
  /// id, else a random uuid (fine under the gateway's dev bypass).
  Future<String> _resolveAppUserId() async {
    final fixed = _fixedAppUserId;
    if (fixed != null) return fixed;
    return _cachedAppUserId ??=
        (await _appUserIdResolver?.call()) ?? const Uuid().v4();
  }

  /// Returns a usable token, verifying entitlement if we don't have a fresh one.
  /// Throws [AiException] with 402 if the gateway reports no premium.
  Future<String> ensureToken({bool forceRefresh = false}) async {
    if (!forceRefresh && _token != null && !_isExpired()) {
      return _token!;
    }

    final appUserId = await _resolveAppUserId();
    final result = await _gateway.verifyEntitlement(appUserId);
    if (!result.premium || result.token == null) {
      throw const AiException('Premium subscription required.', statusCode: 402);
    }

    _token = result.token;
    _expiresAt = result.expiresAt;
    return _token!;
  }

  /// Drops the cached token (e.g. after a 401) so the next call re-verifies.
  void clear() {
    _token = null;
    _expiresAt = null;
  }

  bool _isExpired() {
    if (_expiresAt == null) return true;
    final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    // Refresh a minute early to avoid racing the expiry.
    return nowSeconds >= _expiresAt! - 60;
  }
}
