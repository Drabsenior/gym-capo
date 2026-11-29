import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/app.dart';
import 'package:gym_capo/features/health_check/data/health_status.dart';

import 'account_fakes.dart';
import 'body_fakes.dart';
import 'coach_fakes.dart';
import 'fakes.dart';
import 'progress_fakes.dart';
import 'phase7_fakes.dart';
import 'scan_fakes.dart';
import 'trainer_fakes.dart';
import 'workout_fakes.dart';

/// The whole app (real router, real cubits) with fake repositories on a
/// phone-sized screen.
Future<void> pumpGymCapo(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeProfileRepository? profile,
  FakeExerciseRepository? exercises,
  FakeWorkoutRepository? workouts,
  FakeProgressRepository? progress,
  FakeCoachRepository? coach,
  FakeFoodRepository? food,
  FakeBodyRepository? body,
  FakePhotoSource? photos,
  FakeScanRepository? scan,
  FakeRoutineRepository? routines,
  FakeReviewRepository? review,
  FakeFormCheckRepository? formCheck,
  FakeVideoSource? videos,
  FakeTrainerRepository? trainer,
  FakeLive? live,
  FakeAccountRepository? account,
  FakeFileSharer? sharer,
  FakeNotifier? notifier,
  ManualClock? clock,
}) async {
  final repo = progress ?? FakeProgressRepository();
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    GymCapoApp(
      authRepository: auth,
      profileRepository: profile ?? FakeProfileRepository(),
      healthRepository: FakeHealthRepository(
        () async =>
            const HealthStatus(status: 'ok', app: 'Gym Capo', checks: {}),
      ),
      exerciseRepository: exercises ?? FakeExerciseRepository(),
      workoutRepository: workouts ?? FakeWorkoutRepository(),
      progressRepository: repo,
      coachRepository: coach ?? FakeCoachRepository(),
      foodRepository: food ?? FakeFoodRepository(),
      bodyRepository: body ?? FakeBodyRepository(),
      scanRepository: scan ?? FakeScanRepository(),
      routineRepository: routines ?? FakeRoutineRepository(),
      reviewRepository: review ?? FakeReviewRepository(),
      formCheckRepository: formCheck ?? FakeFormCheckRepository(),
      trainerRepository: trainer ?? FakeTrainerRepository(),
      live: live ?? FakeLive(),
      accountRepository: account ?? FakeAccountRepository(),
      fileSharer: sharer ?? FakeFileSharer(),
      videoSource: videos ?? FakeVideoSource(),
      photoSource: photos ?? FakePhotoSource(),
      milestoneFeed: repo.feed,
      phoneHealth: repo.phoneHealth,
      notifier: notifier ?? FakeNotifier(),
      clock: clock ?? ManualClock(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls [finder] fully on screen, then taps it.
Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
