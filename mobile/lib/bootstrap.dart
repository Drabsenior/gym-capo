import 'dart:io' show Platform;

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/notifications/rest_notifier.dart';
import 'core/storage/session_store.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/exercises/data/exercise_repository.dart';
import 'features/health_check/data/health_repository.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/workout/data/workout_repository.dart';

/// Builds the real app with real dependencies. Used by main() and by the
/// end-to-end tests, which may swap in a different [notifier].
Future<GymCapoApp> buildApp({RestNotifier? notifier}) async {
  final session = SecureSessionStore();
  final restNotifier = notifier ?? LocalRestNotifier();
  await restNotifier.init();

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

  return GymCapoApp(
    authRepository: auth,
    profileRepository: ProfileRepository(dio),
    healthRepository: HealthRepository(dio),
    exerciseRepository: ExerciseRepository(dio),
    workoutRepository: WorkoutRepository(dio),
    restNotifier: restNotifier,
  );
}
