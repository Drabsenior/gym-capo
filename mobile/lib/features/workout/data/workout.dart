import 'package:equatable/equatable.dart';

import '../../exercises/data/exercise.dart';
import '../../routines/data/routine.dart';

enum Difficulty {
  easy('easy', 'Easy', '😌', "Could've done this all day."),
  moderate('moderate', 'Moderate', '🙂', 'Challenging, with reps to spare.'),
  hard('hard', 'Hard', '😤', 'The last reps were a fight.'),
  veryHard('very_hard', 'Very hard', '🥵', 'I saw my ancestors.');

  const Difficulty(this.apiValue, this.label, this.emoji, this.tagline);
  final String apiValue;
  final String label;
  final String emoji;
  final String tagline;

  static Difficulty? fromApi(String? value) =>
      values.where((d) => d.apiValue == value).firstOrNull;
}

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toLocal();

class WorkoutSet extends Equatable {
  const WorkoutSet({
    required this.id,
    required this.position,
    required this.weightKg,
    required this.reps,
    this.isWarmup = false,
    this.restSeconds,
  });

  final int id;
  final int position;
  final double weightKg;
  final int reps;
  final bool isWarmup;
  final int? restSeconds;

  factory WorkoutSet.fromJson(Map<String, dynamic> json) => WorkoutSet(
    id: json['id'] as int,
    position: json['position'] as int,
    weightKg: (json['weight_kg'] as num).toDouble(),
    reps: json['reps'] as int,
    isWarmup: json['is_warmup'] as bool? ?? false,
    restSeconds: json['rest_seconds'] as int?,
  );

  @override
  List<Object?> get props => [
    id,
    position,
    weightKg,
    reps,
    isWarmup,
    restSeconds,
  ];
}

/// One exercise inside a workout, with its sets.
class WorkoutEntry extends Equatable {
  const WorkoutEntry({
    required this.id,
    required this.position,
    required this.exercise,
    this.equipmentNote,
    this.variation,
    this.difficulty,
    this.durationSeconds,
    this.sets = const [],
  });

  final int id;
  final int position;
  final Exercise exercise;
  final String? equipmentNote;
  final String? variation;
  final Difficulty? difficulty;

  /// Time on this machine; known once the exercise is rated.
  final int? durationSeconds;
  final List<WorkoutSet> sets;

  bool get isDone => difficulty != null;

  WorkoutEntry copyWith({
    List<WorkoutSet>? sets,
    Difficulty? difficulty,
    int? durationSeconds,
  }) => WorkoutEntry(
    id: id,
    position: position,
    exercise: exercise,
    equipmentNote: equipmentNote,
    variation: variation,
    difficulty: difficulty ?? this.difficulty,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    sets: sets ?? this.sets,
  );

  factory WorkoutEntry.fromJson(Map<String, dynamic> json) => WorkoutEntry(
    id: json['id'] as int,
    position: json['position'] as int,
    exercise: Exercise.fromJson(json['exercise'] as Map<String, dynamic>),
    equipmentNote: json['equipment_note'] as String?,
    variation: json['variation'] as String?,
    difficulty: Difficulty.fromApi(json['difficulty'] as String?),
    durationSeconds: json['duration_seconds'] as int?,
    sets: (json['sets'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(WorkoutSet.fromJson)
        .toList(),
  );

  @override
  List<Object?> get props => [
    id,
    position,
    exercise,
    equipmentNote,
    variation,
    difficulty,
    durationSeconds,
    sets,
  ];
}

class WorkoutSummary extends Equatable {
  const WorkoutSummary({
    this.durationSeconds = 0,
    this.exercises = 0,
    this.sets = 0,
    this.reps = 0,
    this.volumeKg = 0,
  });

  final int durationSeconds;
  final int exercises;
  final int sets;
  final int reps;
  final double volumeKg;

  factory WorkoutSummary.fromJson(Map<String, dynamic> json) => WorkoutSummary(
    durationSeconds: json['duration_seconds'] as int,
    exercises: json['exercises'] as int,
    sets: json['sets'] as int,
    reps: json['reps'] as int,
    volumeKg: (json['volume_kg'] as num).toDouble(),
  );

  @override
  List<Object?> get props => [durationSeconds, exercises, sets, reps, volumeKg];
}

class Workout extends Equatable {
  const Workout({
    required this.id,
    required this.startedAt,
    this.name,
    this.finishedAt,
    this.summary = const WorkoutSummary(),
    this.entries = const [],
    this.plan,
  });

  final int id;
  final String? name;

  /// The routine it was started from: what's still to do.
  final WorkoutPlan? plan;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final WorkoutSummary summary;
  final List<WorkoutEntry> entries;

  String get title => name ?? 'Workout';

  int get loggedSets => entries.fold(0, (n, e) => n + e.sets.length);

  Workout withEntries(List<WorkoutEntry> entries) => Workout(
    id: id,
    name: name,
    startedAt: startedAt,
    finishedAt: finishedAt,
    summary: summary,
    entries: entries,
    plan: plan,
  );

  /// Planned exercises not added yet, in plan order.
  List<PlannedExercise> get upNext => [
    for (final p in plan?.exercises ?? const <PlannedExercise>[])
      if (!entries.any((e) => e.exercise.id == p.exercise.id)) p,
  ];

  Workout replaceEntry(WorkoutEntry entry) =>
      withEntries([for (final e in entries) e.id == entry.id ? entry : e]);

  factory Workout.fromJson(Map<String, dynamic> json) => Workout(
    id: json['id'] as int,
    name: json['name'] as String?,
    startedAt: _date(json['started_at'])!,
    finishedAt: _date(json['finished_at']),
    summary: WorkoutSummary.fromJson(json['summary'] as Map<String, dynamic>),
    entries: (json['exercises'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(WorkoutEntry.fromJson)
        .toList(),
    plan: json['routine'] == null
        ? null
        : WorkoutPlan.fromJson(json['routine'] as Map<String, dynamic>),
  );

  @override
  List<Object?> get props => [
    id,
    name,
    startedAt,
    finishedAt,
    summary,
    entries,
    plan,
  ];
}

/// What the server's progression advisor says about an exercise.
class Suggestion extends Equatable {
  const Suggestion({
    required this.lastDate,
    required this.lastSets,
    required this.weightKg,
    required this.reps,
    required this.reason,
    this.lastDifficulty,
  });

  final DateTime lastDate;
  final List<(double, int)> lastSets; // (kg, reps)
  final Difficulty? lastDifficulty;
  final double weightKg;
  final int reps;
  final String reason;

  factory Suggestion.fromJson(Map<String, dynamic> json) {
    final last = json['last'] as Map<String, dynamic>;
    final next = json['suggestion'] as Map<String, dynamic>;
    return Suggestion(
      lastDate: DateTime.parse(last['date'] as String),
      lastDifficulty: Difficulty.fromApi(last['difficulty'] as String?),
      lastSets: (last['sets'] as List)
          .cast<Map<String, dynamic>>()
          .map((s) => ((s['weight_kg'] as num).toDouble(), s['reps'] as int))
          .toList(),
      weightKg: (next['weight_kg'] as num).toDouble(),
      reps: next['reps'] as int,
      reason: next['reason'] as String,
    );
  }

  @override
  List<Object?> get props => [lastDate, lastSets, weightKg, reps, reason];
}
