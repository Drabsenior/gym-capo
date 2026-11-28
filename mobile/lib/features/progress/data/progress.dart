import 'package:equatable/equatable.dart';

import '../../../core/format/format.dart';

double _d(Object? v) => (v as num).toDouble();
double? _dn(Object? v) => (v as num?)?.toDouble();

// ── Weight ────────────────────────────────────────────────────────────────

class WeightPoint extends Equatable {
  const WeightPoint(this.date, this.weightKg, this.trendKg);

  final DateTime date;
  final double weightKg;

  /// The average of the last week's weigh-ins. Smoother than the scale.
  final double trendKg;

  factory WeightPoint.fromJson(Map<String, dynamic> j) => WeightPoint(
    parseDate(j['date'] as String),
    _d(j['weight_kg']),
    _d(j['trend_kg']),
  );

  @override
  List<Object?> get props => [date, weightKg, trendKg];
}

/// How the weight is moving relative to the goal. Worked out by the server.
enum WeightPace {
  reached('🏁', 'Target reached!', 'Frame this chart. Then pick a new goal.'),
  tooFast(
    '🐢',
    'Easy there, speedrunner',
    'Losing over 1% a week costs muscle. Eat a little more.',
  ),
  onTrack('🚀', 'On track', 'Keep doing exactly what you are doing.'),
  stalled(
    '🧘',
    'Holding steady',
    'Plateaus are normal. Give it two more weeks.',
  ),
  offTrack(
    '🧭',
    'Drifting the other way',
    'It happens. Check food and steps this week.',
  ),
  unknown(
    '🔍',
    'Need more weigh-ins',
    'Weigh in a few times a week to see a trend.',
  );

  const WeightPace(this.emoji, this.title, this.tip);
  final String emoji;
  final String title;
  final String tip;

  static WeightPace parse(String? v) => switch (v) {
    'reached' => reached,
    'too_fast' => tooFast,
    'on_track' => onTrack,
    'stalled' => stalled,
    'off_track' => offTrack,
    _ => unknown,
  };
}

class WeightSummary extends Equatable {
  const WeightSummary({
    required this.startKg,
    this.targetKg,
    this.latestKg,
    this.trendKg,
    this.changeKg,
    this.toGoKg,
    this.weeklyRateKg,
    this.projectedDate,
    this.pace = WeightPace.unknown,
  });

  final double startKg;
  final double? targetKg;
  final double? latestKg;
  final double? trendKg;
  final double? changeKg;
  final double? toGoKg;
  final double? weeklyRateKg;
  final DateTime? projectedDate;
  final WeightPace pace;

  factory WeightSummary.fromJson(Map<String, dynamic> j) => WeightSummary(
    startKg: _d(j['start_kg']),
    targetKg: _dn(j['target_kg']),
    latestKg: _dn(j['latest_kg']),
    trendKg: _dn(j['trend_kg']),
    changeKg: _dn(j['change_kg']),
    toGoKg: _dn(j['to_go_kg']),
    weeklyRateKg: _dn(j['weekly_rate_kg']),
    projectedDate: j['projected_date'] == null
        ? null
        : parseDate(j['projected_date'] as String),
    pace: WeightPace.parse(j['pace'] as String?),
  );

  @override
  List<Object?> get props => [
    startKg,
    targetKg,
    latestKg,
    trendKg,
    changeKg,
    toGoKg,
    weeklyRateKg,
    projectedDate,
    pace,
  ];
}

class WeightHistory extends Equatable {
  const WeightHistory(this.points, this.summary);

  final List<WeightPoint> points;
  final WeightSummary summary;

  factory WeightHistory.fromJson(Map<String, dynamic> j) => WeightHistory(
    (j['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(WeightPoint.fromJson)
        .toList(),
    WeightSummary.fromJson(j['summary'] as Map<String, dynamic>),
  );

  @override
  List<Object?> get props => [points, summary];
}

// ── Steps ─────────────────────────────────────────────────────────────────

class StepDay extends Equatable {
  const StepDay(this.date, this.steps);

  final DateTime date;

  /// null: nothing recorded that day.
  final int? steps;

  @override
  List<Object?> get props => [date, steps];
}

class StepSummary extends Equatable {
  const StepSummary({
    required this.goal,
    required this.today,
    required this.average,
    required this.daysHitGoal,
    required this.streak,
    this.bestSteps,
  });

  final int goal;
  final int today;
  final int average;
  final int daysHitGoal;
  final int streak;
  final int? bestSteps;

  factory StepSummary.fromJson(Map<String, dynamic> j) => StepSummary(
    goal: j['goal'] as int,
    today: j['today'] as int,
    average: j['average'] as int,
    daysHitGoal: j['days_hit_goal'] as int,
    streak: j['streak'] as int,
    bestSteps: (j['best'] as Map<String, dynamic>?)?['steps'] as int?,
  );

  @override
  List<Object?> get props => [
    goal,
    today,
    average,
    daysHitGoal,
    streak,
    bestSteps,
  ];
}

class StepHistory extends Equatable {
  const StepHistory(this.days, this.summary);

  final List<StepDay> days;
  final StepSummary summary;

  factory StepHistory.fromJson(Map<String, dynamic> j) => StepHistory(
    (j['data'] as List)
        .cast<Map<String, dynamic>>()
        .map((d) => StepDay(parseDate(d['date'] as String), d['steps'] as int?))
        .toList(),
    StepSummary.fromJson(j['summary'] as Map<String, dynamic>),
  );

  @override
  List<Object?> get props => [days, summary];
}

// ── Milestones ────────────────────────────────────────────────────────────

enum MilestoneType {
  bodyWeight('body_weight', '⚖️', 'Body weight', 'Hit a number on the scale'),
  lift('lift', '🏋️', 'Big lift', 'Lift a weight on one exercise'),
  workouts('workouts', '📅', 'Show up', 'Finish a number of workouts'),
  stepDay('step_day', '👟', 'Step day', 'Walk a lot in a single day');

  const MilestoneType(this.apiValue, this.emoji, this.label, this.blurb);
  final String apiValue;
  final String emoji;
  final String label;
  final String blurb;

  static MilestoneType parse(String v) =>
      values.firstWhere((t) => t.apiValue == v);
}

class Milestone extends Equatable {
  const Milestone({
    required this.id,
    required this.type,
    required this.title,
    required this.target,
    required this.percent,
    this.current,
    this.exerciseName,
    this.achievedAt,
  });

  final int id;
  final MilestoneType type;
  final String title;
  final double target;
  final double? current;
  final int percent;
  final String? exerciseName;
  final DateTime? achievedAt;

  bool get achieved => achievedAt != null;

  factory Milestone.fromJson(Map<String, dynamic> j) => Milestone(
    id: j['id'] as int,
    type: MilestoneType.parse(j['type'] as String),
    title: j['title'] as String,
    target: _d(j['target']),
    current: _dn(j['current']),
    percent: j['percent'] as int,
    exerciseName: (j['exercise'] as Map<String, dynamic>?)?['name'] as String?,
    achievedAt: j['achieved_at'] == null
        ? null
        : DateTime.parse(j['achieved_at'] as String).toLocal(),
  );

  @override
  List<Object?> get props => [
    id,
    type,
    title,
    target,
    current,
    percent,
    achievedAt,
  ];
}

// ── Calendar ──────────────────────────────────────────────────────────────

class CalendarWorkout extends Equatable {
  const CalendarWorkout({
    required this.id,
    required this.name,
    required this.durationSeconds,
    required this.sets,
    required this.volumeKg,
  });

  final int id;
  final String? name;
  final int durationSeconds;
  final int sets;
  final double volumeKg;

  String get title => name ?? 'Workout';

  factory CalendarWorkout.fromJson(Map<String, dynamic> j) => CalendarWorkout(
    id: j['id'] as int,
    name: j['name'] as String?,
    durationSeconds: j['duration_seconds'] as int,
    sets: j['sets'] as int,
    volumeKg: _d(j['volume_kg']),
  );

  @override
  List<Object?> get props => [id, name, durationSeconds, sets, volumeKg];
}

class CalendarDay extends Equatable {
  const CalendarDay({
    required this.date,
    this.workouts = const [],
    this.weightKg,
    this.steps,
    this.milestones = const [],
  });

  final DateTime date;
  final List<CalendarWorkout> workouts;
  final double? weightKg;
  final int? steps;
  final List<String> milestones;

  factory CalendarDay.fromJson(Map<String, dynamic> j) => CalendarDay(
    date: parseDate(j['date'] as String),
    workouts: (j['workouts'] as List)
        .cast<Map<String, dynamic>>()
        .map(CalendarWorkout.fromJson)
        .toList(),
    weightKg: _dn(j['weight_kg']),
    steps: j['steps'] as int?,
    milestones: (j['milestones'] as List)
        .cast<Map<String, dynamic>>()
        .map((m) => m['title'] as String)
        .toList(),
  );

  @override
  List<Object?> get props => [date, workouts, weightKg, steps, milestones];
}

class CalendarMonth extends Equatable {
  const CalendarMonth({
    required this.month,
    required this.trainingDays,
    required this.days,
    this.stepGoal,
  });

  /// The first of the month.
  final DateTime month;

  /// ISO weekdays: 1 = Monday … 7 = Sunday.
  final List<int> trainingDays;
  final Map<DateTime, CalendarDay> days;
  final int? stepGoal;

  factory CalendarMonth.fromJson(Map<String, dynamic> j) {
    final days = (j['days'] as List).cast<Map<String, dynamic>>().map(
      CalendarDay.fromJson,
    );
    return CalendarMonth(
      month: parseDate('${j['month']}-01'),
      trainingDays: (j['training_days'] as List).cast<int>(),
      stepGoal: j['step_goal'] as int?,
      days: {for (final d in days) d.date: d},
    );
  }

  @override
  List<Object?> get props => [month, trainingDays, days, stepGoal];
}
