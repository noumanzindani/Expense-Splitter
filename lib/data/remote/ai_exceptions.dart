/// A normalized failure from the AI gateway. [isAuthError] (HTTP 401) tells the
/// repository the entitlement token is stale and a re-verify + retry is worth a
/// shot; other statuses surface to the user.
class AiException implements Exception {
  const AiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isAuthError => statusCode == 401;

  /// True when the user isn't (or is no longer) premium.
  bool get isPaymentRequired => statusCode == 402 || statusCode == 403;

  @override
  String toString() => 'AiException($statusCode): $message';
}
