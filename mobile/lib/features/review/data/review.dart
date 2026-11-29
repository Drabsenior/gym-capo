import 'package:equatable/equatable.dart';

import '../../../core/format/format.dart';

double? _dn(Object? v) => (v as num?)?.toDouble();

/// "down 0.7 kg" style amounts, never signed numbers.
class Amount extends Equatable {
  const Amount(this.kg, this.direction);
  final double kg;
  final String direction;

  static Amount? parse(Object? j) => j is Map<String, dynamic>
      ? Amount((j['kg'] as num).toDouble(), j['direction'] as String)
      : null;

  @override
  List<Object?> get props => [kg, direction];
}

class MuscleVolume {
  const MuscleVolume(this.muscle, this.sets, this.volumeKg);
  final String muscle;
  final int sets;
  final double volumeKg;
}

class PersonalRecord {
  const PersonalRecord(this.exercise, this.estimatedMaxKg, this.previousKg);
  final String exercise;
  final double estimatedMaxKg;
  final double previousKg;
}

class Alongside {
  const Alongside({
    required this.name,
    required this.kind,
    required this.since,
    required this.days,
    this.weight,
    this.workoutsBefore,
    this.workoutsSince,
  });

  final String name;
  final String kind;
  final DateTime since;
  final int days;
  final Amount? weight;
  final double? workoutsBefore;
  final double? workoutsSince;
}

/// One week, Monday to Sunday: the numbers (computed on the server) and
/// the summary in words (AI-written and checked, or a template).
class WeeklyReview extends Equatable {
  const WeeklyReview({
    required this.weekStart,
    required this.previousWeek,
    required this.nextWeek,
    required this.complete,
    required this.summary,
    required this.byAi,
    required this.workouts,
    required this.plannedPerWeek,
    required this.previousWorkouts,
    required this.sets,
    required this.volumeKg,
    required this.byMuscle,
    required this.records,
    required this.weightAverage,
    required this.weightChange,
    required this.toGoal,
    required this.goalReached,
    required this.targetKg,
    required this.stepsAverage,
    required this.stepGoal,
    required this.stepDaysHit,
    required this.foodDays,
    required this.kcalAverage,
    required this.proteinAverage,
    required this.kcalTarget,
    required this.proteinTarget,
    required this.belowSafeMinimum,
    required this.started,
    required this.stopped,
    required this.alongside,
  });

  final DateTime weekStart;
  final DateTime previousWeek;
  final DateTime? nextWeek;
  final bool complete;
  final String summary;

  /// Written by the AI (and passed the checks), not the template.
  final bool byAi;

  final int workouts;
  final int plannedPerWeek;
  final int previousWorkouts;
  final int sets;
  final double volumeKg;
  final List<MuscleVolume> byMuscle;
  final List<PersonalRecord> records;

  final double? weightAverage;
  final Amount? weightChange;
  final Amount? toGoal;
  final bool goalReached;
  final double? targetKg;

  final int? stepsAverage;
  final int stepGoal;
  final int stepDaysHit;

  final int foodDays;
  final int? kcalAverage;
  final int? proteinAverage;
  final int? kcalTarget;
  final int? proteinTarget;
  final bool belowSafeMinimum;

  final List<String> started;
  final List<String> stopped;
  final List<Alongside> alongside;

  DateTime get weekEnd => weekStart.add(const Duration(days: 6));

  factory WeeklyReview.fromJson(Map<String, dynamic> j) {
    final n = j['numbers'] as Map<String, dynamic>;
    final t = n['training'] as Map<String, dynamic>;
    final w = n['weight'] as Map<String, dynamic>;
    final s = n['steps'] as Map<String, dynamic>;
    final f = n['food'] as Map<String, dynamic>;
    final c = n['changes'] as Map<String, dynamic>;
    List<String> names(Object? list) => [
      for (final x in (list as List).cast<Map<String, dynamic>>())
        x['name'] as String,
    ];

    return WeeklyReview(
      weekStart: parseDate(j['week_start'] as String),
      previousWeek: parseDate(j['previous_week'] as String),
      nextWeek: j['next_week'] == null
          ? null
          : parseDate(j['next_week'] as String),
      complete: (n['week'] as Map<String, dynamic>)['complete'] as bool,
      summary: j['summary'] as String,
      byAi: j['summary_source'] == 'ai',
      workouts: t['workouts'] as int,
      plannedPerWeek: t['planned_per_week'] as int,
      previousWorkouts: t['previous_week_workouts'] as int,
      sets: t['sets'] as int,
      volumeKg: (t['volume_kg'] as num).toDouble(),
      byMuscle: [
        for (final m in (t['by_muscle'] as List).cast<Map<String, dynamic>>())
          MuscleVolume(
            m['muscle'] as String,
            m['sets'] as int,
            (m['volume_kg'] as num).toDouble(),
          ),
      ],
      records: [
        for (final r
            in (t['personal_records'] as List).cast<Map<String, dynamic>>())
          PersonalRecord(
            r['exercise'] as String,
            (r['estimated_1rm_kg'] as num).toDouble(),
            (r['previous_best_kg'] as num).toDouble(),
          ),
      ],
      weightAverage: _dn(w['average_kg']),
      weightChange: Amount.parse(w['change_from_previous_week']),
      toGoal: Amount.parse(w['to_goal']),
      goalReached: w['to_goal'] == 'reached',
      targetKg: _dn(w['target_kg']),
      stepsAverage: s['daily_average'] as int?,
      stepGoal: s['goal'] as int,
      stepDaysHit: s['days_hit_goal'] as int,
      foodDays: f['days_logged'] as int,
      kcalAverage: f['average_kcal'] as int?,
      proteinAverage: f['average_protein_g'] as int?,
      kcalTarget: f['target_kcal'] as int?,
      proteinTarget: f['target_protein_g'] as int?,
      belowSafeMinimum: f['average_below_safe_minimum'] as bool,
      started: names(c['started']),
      stopped: names(c['stopped']),
      alongside: [
        for (final a in (c['alongside'] as List).cast<Map<String, dynamic>>())
          Alongside(
            name: a['name'] as String,
            kind: a['kind'] as String,
            since: parseDate(a['since'] as String),
            days: a['days'] as int,
            weight: Amount.parse(a['weight_since_start']),
            workoutsBefore: _dn(a['workouts_per_week_before']),
            workoutsSince: _dn(a['workouts_per_week_since']),
          ),
      ],
    );
  }

  @override
  List<Object?> get props => [weekStart, summary, workouts, byAi];
}
