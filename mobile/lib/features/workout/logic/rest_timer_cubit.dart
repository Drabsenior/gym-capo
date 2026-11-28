import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/notifications/rest_notifier.dart';
import '../../../core/time/clock.dart';

enum RestPhase { idle, running, done }

class RestTimerState extends Equatable {
  const RestTimerState({
    this.phase = RestPhase.idle,
    this.endsAt,
    this.total = Duration.zero,
    this.remaining = Duration.zero,
  });

  final RestPhase phase;
  final DateTime? endsAt;
  final Duration total;
  final Duration remaining;

  /// 1.0 at the start of the rest, 0.0 when it's over.
  double get fraction => total.inMilliseconds == 0
      ? 0
      : (remaining.inMilliseconds / total.inMilliseconds).clamp(0, 1);

  @override
  List<Object?> get props => [phase, endsAt, total, remaining];
}

/// Counts down the rest between sets.
///
/// It stores the moment the rest ends, not a number of seconds left, and
/// works out "remaining" from the clock on every tick. So if the phone
/// sleeps and the app misses ticks, the countdown is still right when it
/// wakes up.
class RestTimerCubit extends Cubit<RestTimerState> {
  RestTimerCubit(this._clock, this._notifier) : super(const RestTimerState());

  final Clock _clock;
  final RestNotifier _notifier;
  StreamSubscription<void>? _ticks;

  void start(Duration rest) {
    final endsAt = _clock.now().add(rest);
    emit(
      RestTimerState(
        phase: RestPhase.running,
        endsAt: endsAt,
        total: rest,
        remaining: rest,
      ),
    );
    _notifier.scheduleRestEnd(endsAt);
    _ticks ??= _clock.ticks.listen((_) => _tick());
  }

  /// +15 s / −15 s buttons.
  void adjust(Duration delta) {
    final endsAt = state.endsAt;
    if (state.phase != RestPhase.running || endsAt == null) return;
    final newEnd = endsAt.add(delta);
    final total = state.total + delta;
    emit(
      RestTimerState(
        phase: RestPhase.running,
        endsAt: newEnd,
        total: total < Duration.zero ? Duration.zero : total,
        remaining: state.remaining,
      ),
    );
    _notifier.scheduleRestEnd(newEnd);
    _tick();
  }

  void skip() {
    _stopTicking();
    _notifier.cancel();
    emit(const RestTimerState());
  }

  /// Hides the "rest over" banner.
  void dismiss() {
    if (state.phase == RestPhase.done) emit(const RestTimerState());
  }

  void _tick() {
    final endsAt = state.endsAt;
    if (state.phase != RestPhase.running || endsAt == null) return;
    final remaining = endsAt.difference(_clock.now());
    if (remaining <= Duration.zero) {
      _stopTicking();
      emit(RestTimerState(phase: RestPhase.done, total: state.total));
    } else {
      emit(
        RestTimerState(
          phase: RestPhase.running,
          endsAt: endsAt,
          total: state.total,
          remaining: remaining,
        ),
      );
    }
  }

  void _stopTicking() {
    _ticks?.cancel();
    _ticks = null;
  }

  @override
  Future<void> close() {
    _stopTicking();
    return super.close();
  }
}
