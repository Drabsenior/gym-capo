import 'dart:async';

import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/session_store.dart';
import 'user.dart';

/// Talks to the auth endpoints and keeps the saved session in step with them.
class AuthRepository {
  AuthRepository(this._dio, this._session, {required this.deviceName});

  final Dio _dio;
  final SessionStore _session;

  /// Names this device's token on the server (shown in a future
  /// "signed-in devices" list).
  final String deviceName;

  final _expired = StreamController<void>.broadcast();

  /// Fires when the server rejects the saved token (revoked or expired).
  Stream<void> get sessionExpired => _expired.stream;

  /// On app start: is there a saved session, and is it still valid?
  Future<User?> restoreSession() async {
    if (await _session.readToken() == null) return null;
    try {
      final user = await _me();
      await _session.saveUser(user);
      return user;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _session.clear();
        return null;
      }
      // Offline or server trouble: open with the last known user rather
      // than signing them out over a bad connection.
      return _session.readUser();
    }
  }

  /// [phone] is E.164, e.g. +251912345678.
  Future<User> login({required String phone, required String pin}) =>
      _authenticate('/auth/login', {'phone': phone, 'pin': pin});

  Future<User> register({
    required String name,
    required String phone,
    required String pin,
    bool trainer = false,
  }) => _authenticate('/auth/register', {
    'name': name,
    if (trainer) 'role': 'trainer',
    'phone': phone,
    'pin': pin,
    // The app already made the user type it twice before sending.
    'pin_confirmation': pin,
  });

  /// Revokes the token on the server if possible; always forgets it locally.
  Future<void> logout() async {
    try {
      await guardApi(() => _dio.post<void>('/auth/logout'));
    } on ApiException {
      // Offline or already revoked: signing out locally is what matters.
    } finally {
      await _session.clear();
    }
  }

  /// The account is gone on the server: forget it here too, quietly.
  Future<void> forget() => _session.clear();

  /// Called by the HTTP interceptor when any request gets a 401.
  Future<void> handleUnauthorized() async {
    await _session.clear();
    _expired.add(null);
  }

  Future<void> cacheUser(User user) => _session.saveUser(user);

  Future<User> _me() => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>('/me');
    return User.fromJson(response.data!['data'] as Map<String, dynamic>);
  });

  Future<User> _authenticate(String path, Map<String, dynamic> body) =>
      guardApi(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          path,
          data: {...body, 'device_name': deviceName},
        );
        final data = response.data!;
        final user = User.fromJson(data['data'] as Map<String, dynamic>);
        await _session.save(token: data['token'] as String, user: user);
        return user;
      });
}
