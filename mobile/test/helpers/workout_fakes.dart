import 'dart:async';

import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/core/network/page.dart';
import 'package:gym_capo/core/notifications/notifier.dart';
import 'package:gym_capo/core/time/clock.dart';
import 'package:gym_capo/features/exercises/data/exercise.dart';
import 'package:gym_capo/features/exercises/data/exercise_repository.dart';
import 'package:gym_capo/features/workout/data/workout.dart';
import 'package:gym_capo/features/workout/data/workout_repository.dart';

const bench = Exercise(
  id: 1,
  name: 'Bench Press',
  category: 'Chest',
  primaryMuscles: ['Chest'],
  equipment: ['Barbell', 'Bench'],
);
const squat = Exercise(
  id: 2,
  name: 'Squat',
  category: 'Legs',
  primaryMuscles: ['Quads'],
  equipment: ['Barbell'],
);
const pushUp = Exercise(
  id: 3,
  name: 'Push-Up',
  category: 'Chest',
  equipment: ['none (bodyweight exercise)'],
);

final benchSuggestion = Suggestion(
  lastDate: DateTime(2026, 11, 25),
  lastSets: const [(60, 8), (60, 7)],
  lastDifficulty: Difficulty.moderate,
  weightKg: 62.5,
  reps: 8,
  reason: 'Solid last time. A small step up.',
);

/// A clock the test moves by hand. Nothing ticks unless the test says so.
class ManualClock implements Clock {
  ManualClock([DateTime? start]) : _now = start ?? DateTime(2026, 11, 28, 9);

  DateTime _now;
  final _ticks = StreamController<void>.broadcast();

  @override
  DateTime now() => _now;

  @override
  Stream<void> get ticks => _ticks.stream;

  void advance(Duration by) {
    _now = _now.add(by);
    _ticks.add(null);
  }
}

class FakeNotifier implements Notifier {
  final scheduled = <DateTime>[];
  final milestones = <String>[];
  int cancels = 0;
  int permissionRequests = 0;

  int dailyReminders = 0;

  @override
  Future<void> init({String? timezone}) async {}

  @override
  Future<void> requestPermission() async => permissionRequests++;

  @override
  Future<void> scheduleRestEnd(DateTime at) async => scheduled.add(at);

  @override
  Future<void> cancel() async => cancels++;

  @override
  Future<void> showMilestone(String title) async => milestones.add(title);

  @override
  Future<void> scheduleDailyPlanReminder({
    int hour = 7,
    int minute = 30,
  }) async => dailyReminders++;

  @override
  Future<void> cancelDailyPlanReminder() async => dailyReminders = 0;

  var weeklyReminders = 0;

  @override
  Future<void> scheduleWeeklyReviewReminder() async => weeklyReminders++;

  @override
  Future<void> cancelWeeklyReviewReminder() async => weeklyReminders = 0;
}

class FakeExerciseRepository implements ExerciseRepository {
  FakeExerciseRepository({
    this.exercises = const [bench, squat, pushUp],
    Map<int, Suggestion?>? suggestions,
  }) : suggestions = suggestions ?? {bench.id: benchSuggestion};

  final List<Exercise> exercises;
  final Map<int, Suggestion?> suggestions;
  final searches = <String>[];

  /// Lets a test hold a search open to check out-of-order replies.
  Completer<void>? gate;

  @override
  Future<Page<Exercise>> search({
    String query = '',
    String? category,
    int page = 1,
  }) async {
    searches.add(query);
    final gate = this.gate;
    if (gate != null && query == 'slow') await gate.future;
    final hits = exercises
        .where((e) => e.name.toLowerCase().contains(query.toLowerCase()))
        .where((e) => category == null || e.category == category)
        .toList();
    // Two items per page so paging can be tested.
    final start = (page - 1) * 2;
    return Page(
      hits.skip(start).take(2).toList(),
      page: page,
      hasMore: start + 2 < hits.length,
    );
  }

  @override
  Future<List<String>> categories() async =>
      exercises.map((e) => e.category).toSet().toList()..sort();

  @override
  Future<Exercise> detail(int id) async =>
      exercises.firstWhere((e) => e.id == id);

  @override
  Future<Suggestion?> suggestion(
    int exerciseId, {
    int? exceptWorkoutId,
  }) async => suggestions[exerciseId];
}

/// Behaves like the API, in memory.
class FakeWorkoutRepository implements WorkoutRepository {
  FakeWorkoutRepository({
    this.exercises = const [bench, squat, pushUp],
    this.current,
  });

  final List<Exercise> exercises;
  Workout? current;
  final finished = <Workout>[];
  ApiException? failNextSet;
  int _ids = 100;

  Workout get _w => current!;

  @override
  Future<Workout?> active() async => current;

  @override
  Future<Workout> start({String? name}) async => current ??= Workout(
    id: 1,
    name: name,
    startedAt: DateTime(2026, 11, 28, 9),
  );

  @override
  Future<Workout> detail(int id) async =>
      finished.firstWhere((w) => w.id == id, orElse: () => _w);

  @override
  Future<Page<Workout>> history({int page = 1}) async =>
      Page(finished.reversed.toList(), page: 1, hasMore: false);

  @override
  Future<WorkoutEntry> addExercise(
    int workoutId,
    int exerciseId, {
    String? equipmentNote,
    String? variation,
  }) async {
    final entry = WorkoutEntry(
      id: _ids++,
      position: _w.entries.length + 1,
      exercise: exercises.firstWhere((e) => e.id == exerciseId),
      equipmentNote: equipmentNote,
      variation: variation,
    );
    current = _w.withEntries([..._w.entries, entry]);
    return entry;
  }

  WorkoutEntry _entry(int id) => _w.entries.firstWhere((e) => e.id == id);

  @override
  Future<WorkoutEntry> rate(
    int workoutId,
    int entryId,
    Difficulty difficulty,
  ) async {
    final updated = _entry(
      entryId,
    ).copyWith(difficulty: difficulty, durationSeconds: 240);
    current = _w.replaceEntry(updated);
    return updated;
  }

  @override
  Future<void> removeExercise(int workoutId, int entryId) async {
    current = _w.withEntries(_w.entries.where((e) => e.id != entryId).toList());
  }

  @override
  Future<WorkoutSet> logSet(
    int workoutId,
    int entryId, {
    required double weightKg,
    required int reps,
    bool isWarmup = false,
    int? restSeconds,
  }) async {
    final error = failNextSet;
    if (error != null) {
      failNextSet = null;
      throw error;
    }
    final entry = _entry(entryId);
    final set = WorkoutSet(
      id: _ids++,
      position: entry.sets.length + 1,
      weightKg: weightKg,
      reps: reps,
      isWarmup: isWarmup,
      restSeconds: restSeconds,
    );
    current = _w.replaceEntry(entry.copyWith(sets: [...entry.sets, set]));
    return set;
  }

  @override
  Future<void> deleteSet(int workoutId, int entryId, int setId) async {
    final entry = _entry(entryId);
    current = _w.replaceEntry(
      entry.copyWith(sets: entry.sets.where((s) => s.id != setId).toList()),
    );
  }

  @override
  Future<Workout> finish(int workoutId) async {
    final working = _w.entries.expand((e) => e.sets).where((s) => !s.isWarmup);
    final done = Workout(
      id: _w.id,
      name: _w.name,
      startedAt: _w.startedAt,
      finishedAt: _w.startedAt.add(const Duration(minutes: 30)),
      entries: _w.entries,
      summary: WorkoutSummary(
        durationSeconds: 1800,
        exercises: _w.entries.length,
        sets: working.length,
        reps: working.fold(0, (n, s) => n + s.reps),
        volumeKg: working.fold(0.0, (v, s) => v + s.weightKg * s.reps),
      ),
    );
    finished.add(done);
    current = null;
    return done;
  }

  @override
  Future<void> discard(int workoutId) async => current = null;
}
