import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';

/// Every failed API call becomes one of these, so the UI deals with one
/// error type instead of Dio's many.
class ApiException extends Equatable implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
    this.reason,
  });

  /// Human-readable, safe to show as-is.
  final String message;

  /// null when the server was never reached (offline, timeout, wrong URL).
  final int? statusCode;

  /// Laravel's 422 validation errors: field name → first message.
  final Map<String, String> fieldErrors;

  /// A machine-readable cause some endpoints add (the camera: "busy",
  /// "blocked", "daily_limit", "failed").
  final String? reason;

  bool get isUnauthorized => statusCode == 401;
  bool get isNetwork => statusCode == null;

  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    if (response == null) {
      return const ApiException(
        "Can't reach the server. Check your connection and try again.",
      );
    }

    final code = response.statusCode;
    final body = response.data;
    final serverMessage = body is Map<String, dynamic>
        ? body['message'] as String?
        : null;

    // Laravel sends per-field errors on 422, and also on the 429 from the
    // PIN lockout, so read them whenever they are there.
    final errors = body is Map<String, dynamic> ? body['errors'] : null;
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      return ApiException(
        serverMessage ?? 'Please fix the highlighted fields.',
        statusCode: code,
        fieldErrors: errors.map(
          (field, messages) =>
              MapEntry(field, (messages as List).first as String),
        ),
      );
    }

    // An endpoint that names a reason also wrote its message for people.
    final reason = body is Map<String, dynamic>
        ? body['reason'] as String?
        : null;
    return ApiException(
      switch (code) {
        _ when reason != null && serverMessage != null => serverMessage,
        401 => 'Your session has ended. Please sign in again.',
        429 => 'Too many attempts. Wait a minute and try again.',
        _ => serverMessage ?? 'Something went wrong ($code). Please try again.',
      },
      statusCode: code,
      reason: reason,
    );
  }

  @override
  List<Object?> get props => [message, statusCode, fieldErrors, reason];

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Runs a Dio call and converts its failure into an [ApiException].
Future<T> guardApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on DioException catch (e) {
    throw ApiException.fromDio(e);
  }
}
