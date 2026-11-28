import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/features/exercises/logic/exercise_library_cubit.dart';

import '../../helpers/workout_fakes.dart';

void main() {
  test('loads categories and the first page, then pages on', () async {
    final cubit = ExerciseLibraryCubit(FakeExerciseRepository());
    await cubit.init();

    expect(cubit.state.categories, ['Chest', 'Legs']);
    expect(cubit.state.items.length, 2);
    expect(cubit.state.hasMore, isTrue);

    await cubit.loadMore();
    expect(cubit.state.items.length, 3);
    expect(cubit.state.hasMore, isFalse);
    await cubit.close();
  });

  test('filters by category', () async {
    final cubit = ExerciseLibraryCubit(FakeExerciseRepository());
    await cubit.init();
    cubit.categoryChanged('Legs');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.items.map((e) => e.name), ['Squat']);
    await cubit.close();
  });

  test('a slow, older search never overwrites a newer one', () async {
    final repo = FakeExerciseRepository()..gate = Completer<void>();
    final cubit = ExerciseLibraryCubit(repo, debounce: Duration.zero);
    await cubit.init();

    cubit.queryChanged('slow');
    await Future<void>.delayed(Duration.zero); // "slow" request is in flight
    cubit.queryChanged('squat');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(cubit.state.items.map((e) => e.name), ['Squat']);

    repo.gate!.complete(); // the old reply finally arrives
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(cubit.state.items.map((e) => e.name), ['Squat']);
    await cubit.close();
  });
}
