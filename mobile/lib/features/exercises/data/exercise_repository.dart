import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/page.dart';
import '../../workout/data/workout.dart';
import 'exercise.dart';

class ExerciseRepository {
  ExerciseRepository(this._dio);

  final Dio _dio;

  Future<Page<Exercise>> search({
    String query = '',
    String? category,
    int page = 1,
  }) => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/exercises',
      queryParameters: {
        if (query.trim().isNotEmpty) 'search': query.trim(),
        'category': ?category,
        'page': page,
      },
    );
    return Page.fromJson(response.data!, Exercise.fromJson);
  });

  Future<List<String>> categories() => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/exercises/categories',
    );
    return (response.data!['data'] as List).cast<String>();
  });

  Future<Exercise> detail(int id) => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>('/exercises/$id');
    return Exercise.fromJson(response.data!['data'] as Map<String, dynamic>);
  });

  /// null when the user has never done this exercise.
  Future<Suggestion?> suggestion(int exerciseId, {int? exceptWorkoutId}) =>
      guardApi(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/exercises/$exerciseId/suggestion',
          queryParameters: {'except_workout': ?exceptWorkoutId},
        );
        final data = response.data!['data'] as Map<String, dynamic>?;
        return data == null ? null : Suggestion.fromJson(data);
      });
}
