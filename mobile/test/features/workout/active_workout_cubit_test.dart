import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/workout/data/workout.dart';
import 'package:gym_capo/features/workout/logic/active_workout_cubit.dart';

import '../../helpers/workout_fakes.dart';

void main() {
  late FakeWorkoutRepository workouts;
  late FakeRestNotifier notifier;
  late ActiveWorkoutCubit cubit;

  setUp(() {
    workouts = FakeWorkoutRepository();
    notifier = FakeRestNotifier();
    cubit = ActiveWorkoutCubit(workouts, FakeExerciseRepository(), notifier);
  });

  tearDown(() => cubit.close());

  WorkoutRunning running() => cubit.state as WorkoutRunning;

  test('nothing running means idle', () async {
    await cubit.load();
    expect(cubit.state, const WorkoutIdle());
  });

  test('a whole session: start, add, log, rate, finish', () async {
    await cubit.start();
    expect(running().workout.entries, isEmpty);
    expect(notifier.permissionRequests, 1, reason: 'asks when it matters');

    await cubit.addExercise(bench, variation: 'Wide grip');
    await Future<void>.delayed(Duration.zero); // suggestion loads after
    final entry = running().workout.entries.single;
    expect(entry.variation, 'Wide grip');
    expect(running().suggestions[bench.id], benchSuggestion);

    expect(
      await cubit.logSet(entry, weightKg: 62.5, reps: 8, restSeconds: 90),
      isTrue,
    );
    expect(running().workout.entries.single.sets.single.weightKg, 62.5);

    await cubit.rate(running().workout.entries.single, Difficulty.hard);
    expect(running().workout.entries.single.difficulty, Difficulty.hard);

    await cubit.finish();
    final done = cubit.state as WorkoutFinished;
    expect(done.workout.summary.volumeKg, 500);

    cubit.dismissSummary();
    expect(cubit.state, const WorkoutIdle());
  });

  test('a failed set shows an error and reports not saved', () async {
    await cubit.start();
    await cubit.addExercise(squat);
    workouts.failNextSet = const ApiException("Can't reach the server.");

    final saved = await cubit.logSet(
      running().workout.entries.single,
      weightKg: 80,
      reps: 5,
    );

    expect(saved, isFalse);
    expect(running().error, "Can't reach the server.");
    expect(running().busy, isFalse);
    expect(running().workout.entries.single.sets, isEmpty);
  });

  test('deleting a set removes it right away', () async {
    await cubit.start();
    await cubit.addExercise(squat);
    await cubit.logSet(running().workout.entries.single, weightKg: 80, reps: 5);
    final entry = running().workout.entries.single;

    await cubit.deleteSet(entry, entry.sets.single);

    expect(running().workout.entries.single.sets, isEmpty);
  });

  test('a never-done exercise is remembered as "no history"', () async {
    await cubit.start();
    await cubit.addExercise(squat);
    await Future<void>.delayed(Duration.zero);

    expect(running().suggestions.containsKey(squat.id), isTrue);
    expect(running().suggestions[squat.id], isNull);
  });
}
