import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/session_store.dart';

/// One configured HTTP client for the whole app.
///
/// `Accept: application/json` makes Laravel answer errors (validation,
/// 401) as JSON instead of HTML redirects.
///
/// `X-Timezone` (an IANA name like "Africa/Addis_Ababa") lets the server
/// work out the user's "today" for streaks, charts and the calendar.
Dio createApiClient({
  required SessionStore session,
  required void Function() onUnauthorized,
  String? timezone,
  List<Interceptor> interceptors = const [],
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Accept': 'application/json', 'X-Timezone': ?timezone},
    ),
  );
  dio.interceptors
    ..add(AuthInterceptor(session, onUnauthorized))
    ..addAll(interceptors);
  return dio;
}

/// Runs around every request: adds the token on the way out, and reports a
/// rejected token on the way back so the app can sign the user out.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._session, this._onUnauthorized);

  final SessionStore _session;
  final void Function() _onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _session.readToken();
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final sentToken = err.requestOptions.headers.containsKey('Authorization');
    if (err.response?.statusCode == 401 && sentToken) _onUnauthorized();
    handler.next(err);
  }
}
