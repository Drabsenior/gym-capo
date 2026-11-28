import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/app.dart';
import 'package:gym_capo/features/health_check/data/health_status.dart';

import 'fakes.dart';
import 'workout_fakes.dart';

/// The whole app (real router, real cubits) with fake repositories on a
/// phone-sized screen.
Future<void> pumpGymCapo(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeProfileRepository? profile,
  FakeExerciseRepository? exercises,
  FakeWorkoutRepository? workouts,
  FakeRestNotifier? notifier,
  ManualClock? clock,
}) async {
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
      restNotifier: notifier ?? FakeRestNotifier(),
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
