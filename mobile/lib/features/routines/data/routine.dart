import 'package:equatable/equatable.dart';

import '../../exercises/data/exercise.dart';

/// One planned line: "Goblet Squat · 3 × 12".
class PlannedExercise extends Equatable {
  const PlannedExercise({
    required this.exercise,
    required this.sets,
    required this.reps,
    this.restSeconds,
    this.note,
  });

  final Exercise exercise;
  final int sets;
  final String reps;
  final int? restSeconds;
  final String? note;

  String get dose => '$sets × ${reps == 'amrap' ? 'max' : reps}';

  factory PlannedExercise.fromJson(Map<String, dynamic> j) => PlannedExercise(
    exercise: Exercise.fromJson(j['exercise'] as Map<String, dynamic>),
    sets: j['sets'] as int,
    reps: j['reps'] as String,
    restSeconds: j['rest_seconds'] as int?,
    note: j['note'] as String?,
  );

  @override
  List<Object?> get props => [exercise, sets, reps, restSeconds, note];
}

/// Where a routine came from.
enum RoutineSource {
  tiktok('tiktok', '🎵', 'TikTok'),
  youtube('youtube', '▶️', 'YouTube'),
  instagram('instagram', '📸', 'Instagram'),
  video('video', '🎬', 'Saved video'),
  manual('manual', '✍️', 'Made by you');

  const RoutineSource(this.apiValue, this.emoji, this.label);
  final String apiValue;
  final String emoji;
  final String label;

  static RoutineSource parse(Object? v) =>
      values.firstWhere((s) => s.apiValue == v, orElse: () => manual);
}

class Routine extends Equatable {
  const Routine({
    required this.id,
    required this.name,
    required this.source,
    required this.exercises,
    this.sourceUrl,
    this.author,
  });

  final int id;
  final String name;
  final RoutineSource source;
  final String? sourceUrl;
  final String? author;
  final List<PlannedExercise> exercises;

  factory Routine.fromJson(Map<String, dynamic> j) => Routine(
    id: j['id'] as int,
    name: j['name'] as String,
    source: RoutineSource.parse(j['source']),
    sourceUrl: j['source_url'] as String?,
    author: j['source_author'] as String?,
    exercises: (j['exercises'] as List)
        .cast<Map<String, dynamic>>()
        .map(PlannedExercise.fromJson)
        .toList(),
  );

  @override
  List<Object?> get props => [id, name, exercises];
}

/// The plan a running workout was started from.
class WorkoutPlan extends Equatable {
  const WorkoutPlan(this.name, this.exercises);
  final String name;
  final List<PlannedExercise> exercises;

  factory WorkoutPlan.fromJson(Map<String, dynamic> j) => WorkoutPlan(
    j['name'] as String,
    (j['exercises'] as List)
        .cast<Map<String, dynamic>>()
        .map(PlannedExercise.fromJson)
        .toList(),
  );

  @override
  List<Object?> get props => [name, exercises];
}

/// One line of an import draft, as the user is checking it.
class DraftLine extends Equatable {
  const DraftLine({
    required this.name,
    required this.sets,
    required this.reps,
    required this.amountsGiven,
    this.exercise,
    this.closeMatch = false,
    this.restSeconds,
    this.note,
  });

  /// What the video called it.
  final String name;

  /// The library exercise it was matched to (or the user picked).
  final Exercise? exercise;

  /// Matched on some words only: worth a look.
  final bool closeMatch;
  final int sets;
  final String reps;
  final int? restSeconds;
  final bool amountsGiven;
  final String? note;

  DraftLine copyWith({Exercise? exercise, int? sets, String? reps}) =>
      DraftLine(
        name: name,
        exercise: exercise ?? this.exercise,
        closeMatch: exercise == null && closeMatch,
        sets: sets ?? this.sets,
        reps: reps ?? this.reps,
        restSeconds: restSeconds,
        amountsGiven: amountsGiven,
        note: note,
      );

  factory DraftLine.fromJson(Map<String, dynamic> j) {
    final e = j['exercise'] as Map<String, dynamic>?;
    return DraftLine(
      name: j['name'] as String,
      exercise: e == null ? null : Exercise.fromJson(e),
      closeMatch: j['match'] == 'close',
      sets: j['sets'] as int,
      reps: j['reps'] as String,
      restSeconds: j['rest_seconds'] as int?,
      amountsGiven: j['amounts_given'] as bool,
      note: j['note'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'exercise_id': exercise?.id,
    'sets': sets,
    'reps': reps,
    'rest_seconds': restSeconds,
    'note': note,
  };

  @override
  List<Object?> get props => [name, exercise, sets, reps];
}

/// What the AI made of a video: nothing is saved until the user says so.
class ImportDraft extends Equatable {
  const ImportDraft({
    required this.isWorkout,
    required this.title,
    required this.lines,
    required this.source,
    required this.model,
    this.sourceUrl,
    this.author,
    this.caption,
  });

  final bool isWorkout;
  final String title;
  final List<DraftLine> lines;
  final RoutineSource source;
  final String? sourceUrl;
  final String? author;
  final String? caption;
  final String model;

  bool get isDemo => model == 'fake';

  ImportDraft copyWith({String? title, List<DraftLine>? lines}) => ImportDraft(
    isWorkout: isWorkout,
    title: title ?? this.title,
    lines: lines ?? this.lines,
    source: source,
    sourceUrl: sourceUrl,
    author: author,
    caption: caption,
    model: model,
  );

  factory ImportDraft.fromJson(Map<String, dynamic> j) => ImportDraft(
    isWorkout: j['is_workout'] as bool,
    title: j['title'] as String,
    lines: (j['exercises'] as List)
        .cast<Map<String, dynamic>>()
        .map(DraftLine.fromJson)
        .toList(),
    source: RoutineSource.parse(j['source']),
    sourceUrl: j['source_url'] as String?,
    author: j['source_author'] as String?,
    caption: j['caption'] as String?,
    model: j['model'] as String,
  );

  Map<String, Object?> toJson() => {
    'name': title,
    'source': source.apiValue,
    'source_url': sourceUrl,
    'source_author': author,
    'exercises': [for (final l in lines) l.toJson()],
  };

  @override
  List<Object?> get props => [title, lines, source];
}
