import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/features/calendar/logic/calendar_cubit.dart';
import 'package:gym_capo/features/progress/data/progress.dart';

import '../../helpers/progress_fakes.dart';

/// Holds each month's answer until the test releases it.
class _SlowRepo extends FakeProgressRepository {
  final pending = <String, Completer<void>>{};

  @override
  Future<CalendarMonth> month(DateTime month) async {
    final key = '${month.year}-${month.month}';
    await (pending[key] = Completer<void>()).future;
    return super.month(month);
  }
}

void main() {
  test('opens on this month with today selected', () async {
    final cubit = CalendarCubit(FakeProgressRepository(), today: today);
    await cubit.load();

    expect(cubit.state.month, DateTime(2026, 11));
    expect(cubit.state.selected, today);
    expect(cubit.state.data!.days, hasLength(1));
  });

  test(
    'moving months selects the 1st, and back to now selects today',
    () async {
      final repo = FakeProgressRepository();
      final cubit = CalendarCubit(repo, today: today);
      await cubit.load();

      await cubit.next();
      expect(cubit.state.month, DateTime(2026, 12));
      expect(cubit.state.selected, DateTime(2026, 12, 1));

      await cubit.previous();
      await cubit.previous();
      expect(cubit.state.month, DateTime(2026, 10));

      await cubit.next();
      expect(cubit.state.selected, today);
      expect(repo.months, [
        '2026-11',
        '2026-12',
        '2026-11',
        '2026-10',
        '2026-11',
      ]);
    },
  );

  test('a slow answer for a month already left is ignored', () async {
    final repo = _SlowRepo();
    final cubit = CalendarCubit(repo, today: today);

    final november = cubit.load();
    final december = cubit.next();
    repo.pending['2026-12']!.complete();
    await december;
    repo.pending['2026-11']!.complete(); // arrives late
    await november;

    expect(cubit.state.month, DateTime(2026, 12));
    expect(cubit.state.data!.month, DateTime(2026, 12));
    expect(cubit.state.loading, isFalse);
  });

  test('selecting a day shows what happened on it', () async {
    final cubit = CalendarCubit(FakeProgressRepository(), today: today);
    await cubit.load();
    cubit.select(DateTime(2026, 11, 24, 18, 30));

    expect(cubit.state.selected, DateTime(2026, 11, 24));
    expect(cubit.state.selectedDay!.workouts.single.title, 'Push day');
  });
}
