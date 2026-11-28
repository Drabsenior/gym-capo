import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/notifications/rest_notifier.dart';
import '../../exercises/data/exercise.dart';
import '../../exercises/data/exercise_repository.dart';
import '../data/workout.dart';
import '../data/workout_repository.dart';

sealed class ActiveWorkoutState extends Equatable {
  const ActiveWorkoutState();

  @override
  List<Object?> get props => [];
}

final class WorkoutLoading extends ActiveWorkoutState {
  const WorkoutLoading();
}

/// Nothing in progress: show "Start workout".
final class WorkoutIdle extends ActiveWorkoutState {
  const WorkoutIdle({this.error});
  final String? error;

  @override
  List<Object?> get props => [error];
}

final class WorkoutRunning extends ActiveWorkoutState {
  const WorkoutRunning(
    this.workout, {
    this.suggestions = const {},
    this.busy = false,
    this.error,
  });

  final Workout workout;

  /// Keyed by exercise id. A key with a null value means "never done before".
  final Map<int, Suggestion?> suggestions;
  final bool busy;

  /// A one-off message for a snackbar.
  final String? error;

  WorkoutRunning copyWith({
    Workout? workout,
    Map<int, Suggestion?>? suggestions,
    bool? busy,
    String? error,
  }) => WorkoutRunning(
    workout ?? this.workout,
    suggestions: suggestions ?? this.suggestions,
    busy: busy ?? this.busy,
    error: error,
  );

  @override
  List<Object?> get props => [workout, suggestions, busy, error];
}

/// Just finished: show the summary until the user taps Done.
final class WorkoutFinished extends ActiveWorkoutState {
  const WorkoutFinished(this.workout);
  final Workout workout;

  @override
  List<Object?> get props => [workout];
}

/// The workout in progress. App-wide, so the Home tab and the rest timer
/// bar can see it from any tab.
class ActiveWorkoutCubit extends Cubit<ActiveWorkoutState> {
  ActiveWorkoutCubit(this._workouts, this._exercises, this._notifier)
    : super(const WorkoutLoading());

  final WorkoutRepository _workouts;
  final ExerciseRepository _exercises;
  final RestNotifier _notifier;

  Future<void> load() async {
    emit(const WorkoutLoading());
    try {
      final workout = await _workouts.active();
      if (workout == null) return emit(const WorkoutIdle());
      emit(WorkoutRunning(workout));
      for (final entry in workout.entries) {
        _loadSuggestion(entry.exercise.id);
      }
    } on ApiException catch (e) {
      emit(WorkoutIdle(error: e.message));
    }
  }

  void reset() => emit(const WorkoutIdle());

  Future<void> start() async {
    try {
      final workout = await _workouts.start();
      emit(WorkoutRunning(workout));
      // Ask for notifications now, when the user can see why they matter.
      await _notifier.requestPermission();
    } on ApiException catch (e) {
      emit(WorkoutIdle(error: e.message));
    }
  }

  Future<void> addExercise(
    Exercise exercise, {
    String? equipmentNote,
    String? variation,
  }) => _whileRunning((running) async {
    final entry = await _workouts.addExercise(
      running.workout.id,
      exercise.id,
      equipmentNote: equipmentNote,
      variation: variation,
    );
    _emitRunning(
      (r) => r.copyWith(
        workout: r.workout.withEntries([...r.workout.entries, entry]),
      ),
    );
    _loadSuggestion(exercise.id);
  });

  /// Returns true when the set was saved, so the screen knows to start the
  /// rest timer.
  Future<bool> logSet(
    WorkoutEntry entry, {
    required double weightKg,
    required int reps,
    bool isWarmup = false,
    int? restSeconds,
  }) async {
    var saved = false;
    await _whileRunning((running) async {
      final set = await _workouts.logSet(
        running.workout.id,
        entry.id,
        weightKg: weightKg,
        reps: reps,
        isWarmup: isWarmup,
        restSeconds: restSeconds,
      );
      _updateEntry(entry.id, (e) => e.copyWith(sets: [...e.sets, set]));
      saved = true;
    });
    return saved;
  }

  Future<void> deleteSet(WorkoutEntry entry, WorkoutSet set) =>
      _whileRunning((running) async {
        // Optimistic: remove it right away; put it back if the server says no.
        _updateEntry(
          entry.id,
          (e) => e.copyWith(sets: e.sets.where((s) => s.id != set.id).toList()),
        );
        try {
          await _workouts.deleteSet(running.workout.id, entry.id, set.id);
        } on ApiException {
          _updateEntry(entry.id, (_) => entry);
          rethrow;
        }
      });

  Future<void> rate(WorkoutEntry entry, Difficulty difficulty) =>
      _whileRunning((running) async {
        final updated = await _workouts.rate(
          running.workout.id,
          entry.id,
          difficulty,
        );
        _updateEntry(entry.id, (_) => updated);
      });

  Future<void> removeExercise(WorkoutEntry entry) =>
      _whileRunning((running) async {
        await _workouts.removeExercise(running.workout.id, entry.id);
        _emitRunning(
          (r) => r.copyWith(
            workout: r.workout.withEntries(
              r.workout.entries.where((e) => e.id != entry.id).toList(),
            ),
          ),
        );
      });

  Future<void> finish() => _whileRunning((running) async {
    final done = await _workouts.finish(running.workout.id);
    emit(WorkoutFinished(done));
  });

  Future<void> discard() => _whileRunning((running) async {
    await _workouts.discard(running.workout.id);
    emit(const WorkoutIdle());
  });

  void dismissSummary() {
    if (state is WorkoutFinished) emit(const WorkoutIdle());
  }

  void clearError() => _emitRunning((r) => r.copyWith());

  /// Runs [action] only while a workout is in progress, shows a spinner
  /// meanwhile, and turns API errors into a snackbar message.
  Future<void> _whileRunning(
    Future<void> Function(WorkoutRunning running) action,
  ) async {
    final current = state;
    if (current is! WorkoutRunning || current.busy) return;
    emit(current.copyWith(busy: true));
    try {
      await action(current);
      _emitRunning((r) => r.copyWith(busy: false));
    } on ApiException catch (e) {
      _emitRunning((r) => r.copyWith(busy: false, error: e.message));
    }
  }

  void _emitRunning(WorkoutRunning Function(WorkoutRunning) change) {
    final current = state;
    if (current is WorkoutRunning && !isClosed) emit(change(current));
  }

  void _updateEntry(int entryId, WorkoutEntry Function(WorkoutEntry) change) {
    _emitRunning((r) {
      final entry = r.workout.entries.firstWhere((e) => e.id == entryId);
      return r.copyWith(workout: r.workout.replaceEntry(change(entry)));
    });
  }

  Future<void> _loadSuggestion(int exerciseId) async {
    final current = state;
    if (current is! WorkoutRunning) return;
    try {
      final suggestion = await _exercises.suggestion(
        exerciseId,
        exceptWorkoutId: current.workout.id,
      );
      _emitRunning(
        (r) =>
            r.copyWith(suggestions: {...r.suggestions, exerciseId: suggestion}),
      );
    } on ApiException {
      // A missing tip is fine; logging still works without it.
    }
  }
}
