/// Where the app gets "now" and its once-a-second tick.
///
/// Timers that read DateTime.now() directly can't be tested without real
/// waiting. Passing a Clock in lets tests move time by hand.
abstract interface class Clock {
  DateTime now();

  /// Fires about once a second, for countdowns and elapsed-time labels.
  Stream<void> get ticks;
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Stream<void> get ticks => Stream<void>.periodic(const Duration(seconds: 1));
}
