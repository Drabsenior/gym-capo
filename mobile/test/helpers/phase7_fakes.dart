import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/form_check/data/form_check.dart';
import 'package:gym_capo/features/review/data/review.dart';
import 'package:gym_capo/features/review/data/review_repository.dart';
import 'package:gym_capo/features/routines/data/routine.dart';
import 'package:gym_capo/features/routines/data/routine_repository.dart';
import 'package:gym_capo/features/workout/data/workout.dart';

import 'workout_fakes.dart';

const squatDraft = ImportDraft(
  isWorkout: true,
  title: 'Quick leg day',
  source: RoutineSource.tiktok,
  sourceUrl: 'https://www.tiktok.com/@coach.selam/video/1',
  author: 'coach.selam',
  model: 'gemini-3.5-flash-lite',
  lines: [
    DraftLine(
      name: 'Squats',
      exercise: squat,
      sets: 3,
      reps: '12',
      amountsGiven: true,
    ),
    DraftLine(
      name: 'Push ups',
      exercise: pushUp,
      sets: 3,
      reps: '10',
      amountsGiven: false,
    ),
    DraftLine(name: 'Sissy squat', sets: 3, reps: '8', amountsGiven: true),
  ],
);

class FakeRoutineRepository implements RoutineRepository {
  FakeRoutineRepository({this.draft = squatDraft, this.workouts, this.error});

  ImportDraft draft;
  final FakeWorkoutRepository? workouts;
  ApiException? error;
  final routines = <Routine>[];
  final links = <(String, String?)>[];
  final videos = <String>[];
  ImportDraft? savedDraft;

  ApiException? _takeError() {
    final e = error;
    error = null;
    return e;
  }

  @override
  Future<ImportDraft> importLink(String url, {String? caption}) async {
    links.add((url, caption));
    final e = _takeError();
    if (e != null) throw e;
    return draft;
  }

  @override
  Future<ImportDraft> importVideo(String path) async {
    videos.add(path);
    return draft;
  }

  @override
  Future<Routine> save(ImportDraft d) async {
    savedDraft = d;
    final routine = Routine(
      id: routines.length + 1,
      name: d.title,
      source: d.source,
      sourceUrl: d.sourceUrl,
      author: d.author,
      exercises: [
        for (final l in d.lines)
          PlannedExercise(exercise: l.exercise!, sets: l.sets, reps: l.reps),
      ],
    );
    routines.insert(0, routine);
    return routine;
  }

  @override
  Future<List<Routine>> list() async => [...routines];

  @override
  Future<void> delete(int id) async => routines.removeWhere((r) => r.id == id);

  @override
  Future<void> start(int id) async {
    final r = routines.firstWhere((r) => r.id == id);
    workouts?.current = Workout(
      id: 50,
      name: r.name,
      startedAt: DateTime(2026, 11, 28, 9),
      plan: WorkoutPlan(r.name, r.exercises),
    );
  }
}

WeeklyReview weekReview({
  bool belowMinimum = false,
  bool byAi = true,
}) => WeeklyReview(
  weekStart: DateTime(2026, 11, 23),
  previousWeek: DateTime(2026, 11, 16),
  nextWeek: null,
  complete: false,
  summary: 'Two of three workouts done and a new Bench Press best of 76 kg.',
  byAi: byAi,
  workouts: 2,
  plannedPerWeek: 3,
  previousWorkouts: 1,
  sets: 5,
  volumeKg: 1775,
  byMuscle: const [MuscleVolume('Chest', 3, 975), MuscleVolume('Legs', 2, 800)],
  records: const [PersonalRecord('Bench Press', 76, 70)],
  weightAverage: 83.2,
  weightChange: const Amount(0.7, 'down'),
  toGoal: const Amount(3.2, 'to lose'),
  goalReached: false,
  targetKg: 80,
  stepsAverage: 8667,
  stepGoal: 8000,
  stepDaysHit: 2,
  foodDays: 3,
  kcalAverage: belowMinimum ? 900 : 2000,
  proteinAverage: 120,
  kcalTarget: 2120,
  proteinTarget: 149,
  belowSafeMinimum: belowMinimum,
  started: const ['Vitamin D'],
  stopped: const [],
  alongside: [
    Alongside(
      name: 'Creatine',
      kind: 'supplement',
      since: DateTime(2026, 11, 1),
      days: 28,
      weight: const Amount(1.8, 'down'),
      workoutsBefore: 1.5,
      workoutsSince: 2.3,
    ),
  ],
);

class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository({WeeklyReview? review})
    : review = review ?? weekReview();

  WeeklyReview review;
  final asked = <DateTime?>[];

  @override
  Future<WeeklyReview> week({DateTime? day, bool fresh = false}) async {
    asked.add(day);
    return review;
  }
}

const squatFeedback = FormFeedback(
  canSee: true,
  summary: 'Solid depth with steady control.',
  repsSeen: 5,
  good: ['Full depth on every rep'],
  fixes: [FormFix('Chest up', 'Keeps the bar over your mid-foot.')],
  stopSigns: [],
  model: 'gemini-3.5-flash-lite',
);

class FakeFormCheckRepository implements FormCheckRepository {
  FakeFormCheckRepository({this.feedback = squatFeedback});

  FormFeedback feedback;
  final sent = <(String, int, bool)>[];

  @override
  Future<FormFeedback> check(
    String path,
    int exerciseId, {
    required bool consent,
  }) async {
    sent.add((path, exerciseId, consent));
    return feedback;
  }
}

class FakeVideoSource implements VideoSource {
  FakeVideoSource({this.path = '/tmp/set.mov'});
  final String? path;
  final asked = <bool>[];

  @override
  Future<String?> pick({required bool camera}) async {
    asked.add(camera);
    return path;
  }
}
