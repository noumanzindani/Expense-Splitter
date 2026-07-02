import 'package:dio/dio.dart';

import 'ai_exceptions.dart';
import 'ai_models.dart';

/// Result of exchanging a store proof for an entitlement token.
class EntitlementResult {
  const EntitlementResult({
    required this.premium,
    required this.token,
    required this.expiresAt,
  });

  final bool premium;
  final String? token;
  final int? expiresAt; // unix seconds

  factory EntitlementResult.fromJson(Map<String, dynamic> json) {
    return EntitlementResult(
      premium: json['premium'] == true,
      token: json['token'] as String?,
      expiresAt: (json['expires_at'] as num?)?.toInt(),
    );
  }
}

/// The set of calls the app makes to the Laravel AI gateway. Abstracted so the
/// repository layer can be tested against a fake without dio/HTTP.
abstract interface class AiGateway {
  Future<EntitlementResult> verifyEntitlement(String appUserId);

  Future<String> categorize({
    required String token,
    required String description,
    String? amount,
    required String currency,
  });

  Future<ParsedExpense> parseExpense({
    required String token,
    required String text,
    required List<String> members,
    required String currency,
  });

  Future<SpendingInsights> insights({
    required String token,
    required Map<String, dynamic> summary,
  });

  Future<ReceiptScan> scanReceipt({
    required String token,
    required List<int> imageBytes,
    required String filename,
    required String mediaType,
  });
}

/// Dio-backed implementation of [AiGateway]. Holds no secrets — the entitlement
/// token is passed in per call by the repository.
class AiGatewayClient implements AiGateway {
  AiGatewayClient({required String baseUrl, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 60),
              headers: {'Accept': 'application/json'},
            ));

  final Dio _dio;

  @override
  Future<EntitlementResult> verifyEntitlement(String appUserId) {
    return _guard(() async {
      final res = await _dio.post<Map<String, dynamic>>(
        '/v1/entitlement/verify',
        data: {'app_user_id': appUserId},
      );
      return EntitlementResult.fromJson(res.data ?? const {});
    });
  }

  @override
  Future<String> categorize({
    required String token,
    required String description,
    String? amount,
    required String currency,
  }) {
    return _guard(() async {
      final res = await _dio.post<Map<String, dynamic>>(
        '/v1/ai/categorize',
        data: {
          'description': description,
          'amount': ?amount,
          'currency': currency,
        },
        options: _auth(token),
      );
      return (res.data?['category'] ?? 'Other').toString();
    });
  }

  @override
  Future<ParsedExpense> parseExpense({
    required String token,
    required String text,
    required List<String> members,
    required String currency,
  }) {
    return _guard(() async {
      final res = await _dio.post<Map<String, dynamic>>(
        '/v1/ai/parse-expense',
        data: {'text': text, 'members': members, 'currency': currency},
        options: _auth(token),
      );
      return ParsedExpense.fromJson(res.data ?? const {});
    });
  }

  @override
  Future<SpendingInsights> insights({
    required String token,
    required Map<String, dynamic> summary,
  }) {
    return _guard(() async {
      final res = await _dio.post<Map<String, dynamic>>(
        '/v1/ai/insights',
        data: {'summary': summary},
        options: _auth(token),
      );
      return SpendingInsights.fromJson(res.data ?? const {});
    });
  }

  @override
  Future<ReceiptScan> scanReceipt({
    required String token,
    required List<int> imageBytes,
    required String filename,
    required String mediaType,
  }) {
    return _guard(() async {
      final form = FormData.fromMap({
        'image': MultipartFile.fromBytes(
          imageBytes,
          filename: filename,
          contentType: DioMediaType.parse(mediaType),
        ),
      });
      final res = await _dio.post<Map<String, dynamic>>(
        '/v1/ai/receipt-scan',
        data: form,
        options: _auth(token),
      );
      return ReceiptScan.fromJson(res.data ?? const {});
    });
  }

  Options _auth(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  /// Runs a dio call and normalizes any failure into an [AiException] carrying
  /// the gateway's own error message and status where available.
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final body = e.response?.data;
      final message = (body is Map && body['error'] is String)
          ? body['error'] as String
          : _defaultMessage(e);
      throw AiException(message, statusCode: status);
    }
  }

  String _defaultMessage(DioException e) {
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout =>
        'The AI service timed out. Please try again.',
      DioExceptionType.connectionError =>
        'Could not reach the AI service. Check your connection.',
      _ => 'Something went wrong talking to the AI service.',
    };
  }
}
