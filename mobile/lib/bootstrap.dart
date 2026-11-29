import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/notifications/notifier.dart';
import 'features/account/data/account_repository.dart';
import 'core/realtime/live.dart';
import 'core/storage/session_store.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/body/data/body_repository.dart';
import 'features/form_check/data/form_check.dart';
import 'features/review/data/review_repository.dart';
import 'features/routines/data/routine_repository.dart';
import 'features/scan/data/scan_repository.dart';
import 'features/trainer/data/trainer_repository.dart';
import 'features/coach/data/coach_repository.dart';
import 'features/food/data/food_repository.dart';
import 'features/exercises/data/exercise_repository.dart';
import 'features/health_check/data/health_repository.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/progress/data/milestone_feed.dart';
import 'features/progress/data/phone_health.dart';
import 'features/progress/data/progress_repository.dart';
import 'features/workout/data/workout_repository.dart';

/// Builds the real app with real dependencies. Used by main() and by the
/// end-to-end tests, which may swap in a different [notifier] or
/// [phoneHealth].
Future<GymCapoApp> buildApp({
  Notifier? notifier,
  PhoneHealth? phoneHealth,
  PhotoSource? photoSource,
  VideoSource? videoSource,
}) async {
  final session = SecureSessionStore();
  final timezone = await _timezone();
  final appNotifier = notifier ?? LocalNotifier();
  await appNotifier.init(timezone: timezone);
  final milestones = MilestoneFeed();

  // The HTTP client must tell the auth repository about 401s, and the auth
  // repository needs the HTTP client. `late` breaks the loop: the callback
  // only runs after both exist.
  late final AuthRepository auth;
  final dio = createApiClient(
    session: session,
    onUnauthorized: () => auth.handleUnauthorized(),
    timezone: timezone,
    interceptors: [MilestoneInterceptor(milestones)],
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
    progressRepository: ProgressRepository(dio),
    coachRepository: CoachRepository(dio),
    foodRepository: FoodRepository(dio),
    bodyRepository: BodyRepository(dio),
    scanRepository: ScanRepository(dio),
    routineRepository: RoutineRepository(dio),
    reviewRepository: ReviewRepository(dio),
    formCheckRepository: FormCheckRepository(dio),
    trainerRepository: TrainerRepository(dio),
    accountRepository: AccountRepository(dio),
    live: ReverbLive(dio),
    phoneHealth: phoneHealth ?? DevicePhoneHealth(),
    milestoneFeed: milestones,
    photoSource: photoSource,
    videoSource: videoSource,
    notifier: appNotifier,
  );
}

/// The phone's timezone as an IANA name. If the platform won't say, the
/// server keeps using whatever it had (UTC for a new account).
Future<String?> _timezone() async {
  try {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (e) {
    debugPrint('Timezone: $e');
    return null;
  }
}
