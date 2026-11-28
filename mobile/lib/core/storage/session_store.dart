import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/data/user.dart';

/// Keeps the login token, plus the last known user so the app can open
/// signed-in while offline.
abstract interface class SessionStore {
  Future<String?> readToken();
  Future<User?> readUser();
  Future<void> save({required String token, required User user});
  Future<void> saveUser(User user);
  Future<void> clear();
}

/// Stores the session in the Keychain (iOS) / Keystore-backed storage
/// (Android) rather than plain preferences, because the token is a password
/// equivalent.
class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  final FlutterSecureStorage _storage;

  // Every API request needs the token; reading it from the platform each
  // time would be a needless round trip, so it is cached in memory.
  String? _token;
  bool _loaded = false;

  @override
  Future<String?> readToken() async {
    if (!_loaded) {
      _token = await _storage.read(key: _tokenKey);
      _loaded = true;
    }
    return _token;
  }

  @override
  Future<User?> readUser() async {
    final raw = await _storage.read(key: _userKey);
    if (raw == null) return null;
    try {
      return User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // saved by an older app version; ignore it
    }
  }

  @override
  Future<void> save({required String token, required User user}) async {
    _token = token;
    _loaded = true;
    await _storage.write(key: _tokenKey, value: token);
    await saveUser(user);
  }

  @override
  Future<void> saveUser(User user) =>
      _storage.write(key: _userKey, value: jsonEncode(user.toJson()));

  @override
  Future<void> clear() async {
    _token = null;
    _loaded = true;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}
