import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/page.dart';
import 'workout.dart';

class WorkoutRepository {
  WorkoutRepository(this._dio);

  final Dio _dio;

  Workout _workout(Response<dynamic> r) => Workout.fromJson(
    (r.data as Map<String, dynamic>)['data'] as Map<String, dynamic>,
  );

  /// The workout in progress, or null (the API answers 204 No Content).
  Future<Workout?> active() => guardApi(() async {
    final r = await _dio.get<dynamic>('/workouts/active');
    return r.data is Map<String, dynamic> ? _workout(r) : null;
  });

  Future<Workout> start({String? name}) => guardApi(
    () async => _workout(await _dio.post('/workouts', data: {'name': ?name})),
  );

  Future<Workout> detail(int id) =>
      guardApi(() async => _workout(await _dio.get('/workouts/$id')));

  Future<Page<Workout>> history({int page = 1}) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>(
      '/workouts',
      queryParameters: {'page': page},
    );
    return Page.fromJson(r.data!, Workout.fromJson);
  });

  Future<WorkoutEntry> addExercise(
    int workoutId,
    int exerciseId, {
    String? equipmentNote,
    String? variation,
  }) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/workouts/$workoutId/exercises',
      data: {
        'exercise_id': exerciseId,
        'equipment_note': ?equipmentNote,
        'variation': ?variation,
      },
    );
    return WorkoutEntry.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<WorkoutEntry> rate(
    int workoutId,
    int entryId,
    Difficulty difficulty,
  ) => guardApi(() async {
    final r = await _dio.patch<Map<String, dynamic>>(
      '/workouts/$workoutId/exercises/$entryId',
      data: {'difficulty': difficulty.apiValue},
    );
    return WorkoutEntry.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<void> removeExercise(int workoutId, int entryId) => guardApi(
    () => _dio.delete<void>('/workouts/$workoutId/exercises/$entryId'),
  );

  Future<WorkoutSet> logSet(
    int workoutId,
    int entryId, {
    required double weightKg,
    required int reps,
    bool isWarmup = false,
    int? restSeconds,
  }) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/workouts/$workoutId/exercises/$entryId/sets',
      data: {
        'weight_kg': weightKg,
        'reps': reps,
        'is_warmup': isWarmup,
        'rest_seconds': ?restSeconds,
      },
    );
    return WorkoutSet.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<void> deleteSet(int workoutId, int entryId, int setId) => guardApi(
    () => _dio.delete<void>(
      '/workouts/$workoutId/exercises/$entryId/sets/$setId',
    ),
  );

  Future<Workout> finish(int workoutId) => guardApi(
    () async => _workout(await _dio.post('/workouts/$workoutId/finish')),
  );

  Future<void> discard(int workoutId) =>
      guardApi(() => _dio.delete<void>('/workouts/$workoutId'));
}
