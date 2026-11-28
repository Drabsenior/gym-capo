import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/milestone_feed.dart';
import '../data/phone_health.dart';
import '../data/progress.dart';
import '../data/progress_repository.dart';

/// Loads with [fetch], keeping the old data on screen while it works.
mixin _Loads<T> on Cubit<Loadable<T>> {
  Future<T> fetch();

  Future<void> load() async {
    emit(state.reloading());
    try {
      final value = await fetch();
      if (!isClosed) emit(state.loaded(value));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }
}

/// Runs a change, then reloads. Returns the error message, or null if it
/// worked, so a bottom sheet can stay open and show what went wrong.
Future<String?> _change(
  Future<void> Function() action,
  Future<void> Function() reload,
) async {
  try {
    await action();
  } on ApiException catch (e) {
    return e.fieldErrors.values.firstOrNull ?? e.message;
  }
  await reload();
  return null;
}

class WeightCubit extends Cubit<Loadable<WeightHistory>>
    with _Loads<WeightHistory> {
  WeightCubit(this._repo) : super(const Loadable());

  final ProgressRepository _repo;

  /// Days shown on the chart.
  int days = 90;

  @override
  Future<WeightHistory> fetch() => _repo.weights(days: days);

  Future<void> showDays(int value) {
    days = value;
    return load();
  }

  Future<String?> log(DateTime day, double kg) =>
      _change(() => _repo.logWeight(day, kg), load);

  Future<String?> delete(DateTime day) =>
      _change(() => _repo.deleteWeight(day), load);
}

class StepsCubit extends Cubit<Loadable<StepHistory>> with _Loads<StepHistory> {
  StepsCubit(this._repo) : super(const Loadable());

  final ProgressRepository _repo;

  @override
  Future<StepHistory> fetch() => _repo.steps(days: 14);

  Future<String?> log(DateTime day, int steps) =>
      _change(() => _repo.logSteps(day, steps), load);

  Future<String?> setGoal(int goal) =>
      _change(() => _repo.setStepGoal(goal), load);
}

class MilestonesCubit extends Cubit<Loadable<List<Milestone>>>
    with _Loads<List<Milestone>> {
  MilestonesCubit(this._repo, MilestoneFeed feed) : super(const Loadable()) {
    // When something else reaches a milestone (a finished workout), the
    // list here should show it as done without a manual refresh.
    _sub = feed.stream.listen((_) => load());
  }

  final ProgressRepository _repo;
  late final StreamSubscription<Milestone> _sub;

  @override
  Future<List<Milestone>> fetch() => _repo.milestones();

  Future<String?> create(
    MilestoneType type,
    double target, {
    int? exerciseId,
  }) => _change(
    () => _repo.createMilestone(type, target, exerciseId: exerciseId),
    load,
  );

  /// Disappears at once; comes back if the server refuses.
  Future<void> delete(int id) async {
    final before = state.data;
    if (before != null) {
      emit(state.loaded(before.where((m) => m.id != id).toList()));
    }
    try {
      await _repo.deleteMilestone(id);
    } on ApiException catch (e) {
      emit(Loadable(data: before, error: e));
    }
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}

sealed class HealthSyncState {
  const HealthSyncState();
}

final class HealthSyncIdle extends HealthSyncState {
  const HealthSyncIdle();
}

final class HealthSyncRunning extends HealthSyncState {
  const HealthSyncRunning();
}

final class HealthSyncDone extends HealthSyncState {
  const HealthSyncDone(this.message);
  final String message;
}

/// Copies the last month of steps and weight from the phone's health app.
class HealthSyncCubit extends Cubit<HealthSyncState> {
  HealthSyncCubit(this._health, this._repo) : super(const HealthSyncIdle());

  final PhoneHealth _health;
  final ProgressRepository _repo;

  static const days = 30;

  /// Shown only when the phone has a health store.
  Future<bool> available() => _health.isAvailable();

  String get source => _health.name;

  Future<void> sync({DateTime? now}) async {
    if (state is HealthSyncRunning) return;
    emit(const HealthSyncRunning());

    if (!await _health.requestAccess()) {
      emit(
        HealthSyncDone(
          'No access to ${_health.name}. You can still log by hand 👍',
        ),
      );
      return;
    }

    final from = dateOnly(
      now ?? DateTime.now(),
    ).subtract(const Duration(days: days - 1));
    try {
      final steps = await _health.dailySteps(from);
      final weights = await _health.dailyWeights(from);
      if (steps.isEmpty && weights.isEmpty) {
        emit(
          HealthSyncDone(
            '${_health.name} has nothing for the last $days days. Lazy month? 😅',
          ),
        );
        return;
      }
      await _repo.syncFromPhone(steps: steps, weights: weights);
      emit(
        HealthSyncDone(
          'Synced ${steps.length} days of steps and ${weights.length} weigh-ins ✅',
        ),
      );
    } on ApiException catch (e) {
      emit(HealthSyncDone(e.message));
    } catch (_) {
      emit(
        HealthSyncDone("Couldn't read ${_health.name}. Try again in a bit."),
      );
    }
  }
}
