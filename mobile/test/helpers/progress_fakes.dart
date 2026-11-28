import 'package:gym_capo/core/format/format.dart';
import 'package:gym_capo/features/progress/data/milestone_feed.dart';
import 'package:gym_capo/features/progress/data/phone_health.dart';
import 'package:gym_capo/features/progress/data/progress.dart';
import 'package:gym_capo/features/progress/data/progress_repository.dart';

/// Today in every progress test.
final today = DateTime(2026, 11, 28);

const weightSummary = WeightSummary(
  startKg: 84,
  targetKg: 78,
  latestKg: 82,
  trendKg: 82.3,
  changeKg: -1.7,
  toGoKg: -4.3,
  weeklyRateKg: -0.5,
  pace: WeightPace.onTrack,
);

const benchMilestone = Milestone(
  id: 1,
  type: MilestoneType.lift,
  title: 'Bench Press 60 kg',
  target: 60,
  current: 57.5,
  percent: 95,
  exerciseName: 'Bench Press',
);

const weightMilestone = Milestone(
  id: 2,
  type: MilestoneType.bodyWeight,
  title: 'Reach 80 kg',
  target: 80,
  current: 82,
  percent: 50,
);

/// In memory, and it plays the server's part for milestones: a weigh-in at
/// or under a weight milestone's target "reaches" it, and the reached
/// milestone goes into [feed] just as the real interceptor would put it.
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({
    List<Milestone>? milestones,
    this.phoneHealth = const NoPhoneHealth(),
  }) : _milestones = milestones ?? [benchMilestone, weightMilestone];

  final feed = MilestoneFeed();
  final PhoneHealth phoneHealth;
  final weighIns = <DateTime, double>{
    today.subtract(const Duration(days: 7)): 82.5,
    today: 82,
  };
  final stepCounts = <DateTime, int>{
    today: 3200,
    today.subtract(const Duration(days: 1)): 9100,
  };
  final synced = <String, Map<DateTime, num>>{};
  final months = <String>[];
  List<Milestone> _milestones;
  int stepGoal = 8000;

  /// Set to make the next call fail with this error.
  Object? failWith;

  void _maybeFail() {
    final e = failWith;
    if (e != null) {
      failWith = null;
      throw e;
    }
  }

  @override
  Future<WeightHistory> weights({int days = 90}) async {
    _maybeFail();
    final points = [
      for (final e
          in weighIns.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        WeightPoint(e.key, e.value, e.value),
    ];
    return WeightHistory(
      points,
      weightSummary.copyWithLatest(
        points.isEmpty ? null : points.last.weightKg,
      ),
    );
  }

  @override
  Future<void> logWeight(DateTime day, double kg) async {
    _maybeFail();
    weighIns[dateOnly(day)] = kg;
    for (final m in [..._milestones]) {
      if (m.type == MilestoneType.bodyWeight && !m.achieved && kg <= m.target) {
        final done = Milestone(
          id: m.id,
          type: m.type,
          title: m.title,
          target: m.target,
          current: kg,
          percent: 100,
          achievedAt: today,
        );
        _milestones = [for (final x in _milestones) x.id == m.id ? done : x];
        feed.add(done);
      }
    }
  }

  @override
  Future<void> deleteWeight(DateTime day) async =>
      weighIns.remove(dateOnly(day));

  @override
  Future<StepHistory> steps({int days = 14}) async {
    _maybeFail();
    final list = [
      for (var i = days - 1; i >= 0; i--)
        StepDay(
          today.subtract(Duration(days: i)),
          stepCounts[today.subtract(Duration(days: i))],
        ),
    ];
    final values = stepCounts.values;
    return StepHistory(
      list,
      StepSummary(
        goal: stepGoal,
        today: stepCounts[today] ?? 0,
        average: values.isEmpty
            ? 0
            : values.reduce((a, b) => a + b) ~/ values.length,
        daysHitGoal: values.where((s) => s >= stepGoal).length,
        streak:
            (stepCounts[today.subtract(const Duration(days: 1))] ?? 0) >=
                stepGoal
            ? 1
            : 0,
      ),
    );
  }

  @override
  Future<void> logSteps(DateTime day, int count) async =>
      stepCounts[dateOnly(day)] = count;

  @override
  Future<void> setStepGoal(int goal) async => stepGoal = goal;

  @override
  Future<void> syncFromPhone({
    required Map<DateTime, int> steps,
    required Map<DateTime, double> weights,
  }) async {
    _maybeFail();
    synced['steps'] = steps;
    synced['weights'] = weights;
  }

  @override
  Future<List<Milestone>> milestones() async {
    _maybeFail();
    return [..._milestones];
  }

  @override
  Future<Milestone> createMilestone(
    MilestoneType type,
    double target, {
    int? exerciseId,
  }) async {
    _maybeFail();
    final m = Milestone(
      id: _milestones.length + 10,
      type: type,
      title: '${type.label} ${target.round()}',
      target: target,
      percent: 0,
    );
    _milestones = [..._milestones, m];
    return m;
  }

  @override
  Future<void> deleteMilestone(int id) async {
    _maybeFail();
    _milestones = _milestones.where((m) => m.id != id).toList();
  }

  @override
  Future<CalendarMonth> month(DateTime month) async {
    _maybeFail();
    months.add(isoDate(month).substring(0, 7));
    final days = <DateTime, CalendarDay>{};
    if (month.month == today.month) {
      final workoutDay = DateTime(2026, 11, 24);
      days[workoutDay] = CalendarDay(
        date: workoutDay,
        workouts: const [
          CalendarWorkout(
            id: 41,
            name: 'Push day',
            durationSeconds: 3300,
            sets: 9,
            volumeKg: 3840,
          ),
        ],
        weightKg: 82.4,
        milestones: const ['Reach 83 kg'],
      );
    }
    return CalendarMonth(
      month: month,
      trainingDays: const [1, 3, 5],
      days: days,
      stepGoal: stepGoal,
    );
  }

  @override
  Future<Uri> calendarSubscription() async =>
      Uri.parse('webcal://localhost/api/calendar/feed/abc.ics');
}

extension on WeightSummary {
  WeightSummary copyWithLatest(double? latest) => WeightSummary(
    startKg: startKg,
    targetKg: targetKg,
    latestKg: latest,
    trendKg: trendKg,
    changeKg: changeKg,
    toGoKg: toGoKg,
    weeklyRateKg: weeklyRateKg,
    projectedDate: projectedDate,
    pace: pace,
  );
}

class FakePhoneHealth implements PhoneHealth {
  FakePhoneHealth({
    this.allow = true,
    this.stepsData = const {},
    this.weightData = const {},
  });

  final bool allow;
  final Map<DateTime, int> stepsData;
  final Map<DateTime, double> weightData;
  DateTime? askedFrom;

  @override
  String get name => 'Apple Health';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> requestAccess() async => allow;

  @override
  Future<Map<DateTime, int>> dailySteps(DateTime from) async {
    askedFrom = from;
    return stepsData;
  }

  @override
  Future<Map<DateTime, double>> dailyWeights(DateTime from) async => weightData;
}
