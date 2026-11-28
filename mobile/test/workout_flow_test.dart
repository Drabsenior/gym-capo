import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/workout_fakes.dart';

void main() {
  testWidgets('a full gym session: start, add, log, rest, rate, finish', (
    tester,
  ) async {
    final workouts = FakeWorkoutRepository();
    final notifier = FakeNotifier();
    final clock = ManualClock();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      workouts: workouts,
      notifier: notifier,
      clock: clock,
    );

    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    expect(find.text('Ready to lift?'), findsOneWidget);

    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    expect(find.text('WORKOUT IN PROGRESS'), findsOneWidget);

    // Pick an exercise from the library, choose a variation.
    await tester.tap(find.text('Add your first exercise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bench Press'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wide grip'));
    await tester.pump();
    await tester.tap(find.text('Add to workout'));
    await tester.pumpAndSettle();

    expect(find.text('Wide grip'), findsOneWidget);
    expect(
      find.text('🎯 Aim for 62.5 kg × 8. Solid last time. A small step up.'),
      findsOneWidget,
    );

    // Log a set: prefilled from the suggestion, so one tap does it.
    await scrollAndTap(tester, find.text('Log set'));
    expect(find.text('Set 1'), findsOneWidget);
    await scrollAndTap(tester, find.text('Log set 💪'));

    expect(find.text('62.5 kg × 8'), findsOneWidget);
    expect(workouts.current!.entries.single.sets.single.restSeconds, 90);

    // The rest timer starts and a notification is scheduled for its end.
    expect(find.byKey(const Key('rest_remaining')), findsOneWidget);
    expect(find.text('1:30'), findsOneWidget);
    expect(
      notifier.scheduled.single,
      clock.now().add(const Duration(seconds: 90)),
    );

    clock.advance(const Duration(seconds: 91));
    await tester.pumpAndSettle();
    expect(find.text('Rest over! Back to it 💪'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    // Rate it.
    await scrollAndTap(tester, find.text('Done? Rate it'));
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    expect(find.text('😤 Hard · 4 min on this one'), findsOneWidget);

    // Finish.
    await scrollAndTap(tester, find.text('Finish workout 🏁'));
    expect(find.text('Workout complete!'), findsOneWidget);
    expect(
      find.text("That's like lifting 1.3 grand pianos 🎹"),
      findsOneWidget,
    );
    expect(workouts.finished, hasLength(1));

    await scrollAndTap(tester, find.text('Done'));
    expect(find.text('Ready to lift?'), findsOneWidget);
  });

  testWidgets('All workouts lists finished ones', (tester) async {
    final workouts = FakeWorkoutRepository();
    await workouts.start(name: 'Leg day');
    final entry = await workouts.addExercise(1, squat.id);
    await workouts.logSet(1, entry.id, weightKg: 100, reps: 5);
    await workouts.finish(1);

    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      workouts: workouts,
    );
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('All workouts'));
    await tester.pumpAndSettle();

    expect(find.text('Leg day'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('📦 500 kg'), findsOneWidget);
  });

  testWidgets('Home shows a running workout and jumps back to it', (
    tester,
  ) async {
    final workouts = FakeWorkoutRepository();
    await workouts.start();

    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      workouts: workouts,
    );

    expect(find.text('🔥 Workout in progress'), findsOneWidget);
    await scrollAndTap(tester, find.text('Jump back in'));
    expect(find.text('WORKOUT IN PROGRESS'), findsOneWidget);
  });

  testWidgets('the Library searches and opens an exercise', (tester) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
    );

    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse exercises'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('exercise_search')), 'squ');
    await tester.pump(const Duration(milliseconds: 350)); // debounce
    await tester.pumpAndSettle();

    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Bench Press'), findsNothing);

    await tester.tap(find.text('Squat'));
    await tester.pumpAndSettle();
    expect(find.text('Works'), findsOneWidget);
    expect(find.text('Quads'), findsOneWidget);
  });
}
