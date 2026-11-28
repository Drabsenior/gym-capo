import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/features/workout/logic/rest_timer_cubit.dart';

import '../../helpers/workout_fakes.dart';

void main() {
  late ManualClock clock;
  late FakeRestNotifier notifier;
  late RestTimerCubit timer;

  setUp(() {
    clock = ManualClock();
    notifier = FakeRestNotifier();
    timer = RestTimerCubit(clock, notifier);
  });

  tearDown(() => timer.close());

  test('counts down from the clock and schedules the notification', () async {
    timer.start(const Duration(seconds: 90));
    expect(timer.state.phase, RestPhase.running);
    expect(
      notifier.scheduled.single,
      clock.now().add(const Duration(seconds: 90)),
    );

    clock.advance(const Duration(seconds: 30));
    await Future<void>.delayed(Duration.zero);
    expect(timer.state.remaining, const Duration(seconds: 60));
    expect(timer.state.fraction, closeTo(2 / 3, 0.001));
  });

  test('a missed tick (phone asleep) still lands on the right time', () async {
    timer.start(const Duration(seconds: 90));
    clock.advance(const Duration(seconds: 85)); // one tick after 85 s
    await Future<void>.delayed(Duration.zero);
    expect(timer.state.remaining, const Duration(seconds: 5));
  });

  test('+15 s moves the end and reschedules', () async {
    timer.start(const Duration(seconds: 60));
    timer.adjust(const Duration(seconds: 15));

    expect(timer.state.remaining, const Duration(seconds: 75));
    expect(timer.state.total, const Duration(seconds: 75));
    expect(
      notifier.scheduled.last,
      clock.now().add(const Duration(seconds: 75)),
    );
  });

  test('finishes when the time is up, and can be dismissed', () async {
    timer.start(const Duration(seconds: 60));
    clock.advance(const Duration(seconds: 61));
    await Future<void>.delayed(Duration.zero);
    expect(timer.state.phase, RestPhase.done);

    timer.dismiss();
    expect(timer.state.phase, RestPhase.idle);
  });

  test('skip cancels the notification', () {
    timer.start(const Duration(seconds: 60));
    timer.skip();

    expect(timer.state.phase, RestPhase.idle);
    expect(notifier.cancels, 1);
  });
}
