import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/session_store.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/health_check/data/health_repository.dart';
import 'features/profile/data/profile_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final session = SecureSessionStore();

  // The HTTP client must tell the auth repository about 401s, and the auth
  // repository needs the HTTP client. `late` breaks the loop: the callback
  // only runs after both exist.
  late final AuthRepository auth;
  final dio = createApiClient(
    session: session,
    onUnauthorized: () => auth.handleUnauthorized(),
  );
  auth = AuthRepository(
    dio,
    session,
    deviceName: Platform.isIOS ? 'iOS app' : 'Android app',
  );

  runApp(
    GymCapoApp(
      authRepository: auth,
      profileRepository: ProfileRepository(dio),
      healthRepository: HealthRepository(dio),
    ),
  );
}
