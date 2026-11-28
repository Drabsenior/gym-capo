import 'package:dio/dio.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import 'progress.dart';

/// Weight, steps, milestones and the calendar.
///
/// Dates are calendar days on the phone. The server reads the phone's
/// timezone from the X-Timezone header, so both agree on what "today" is.
class ProgressRepository {
  ProgressRepository(this._dio);

  final Dio _dio;

  Future<WeightHistory> weights({int days = 90}) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>(
      '/weigh-ins',
      queryParameters: {'days': days},
    );
    return WeightHistory.fromJson(r.data!);
  });

  Future<void> logWeight(DateTime day, double kg) => guardApi(
    () => _dio.put<void>('/weigh-ins/${isoDate(day)}', data: {'weight_kg': kg}),
  );

  Future<void> deleteWeight(DateTime day) =>
      guardApi(() => _dio.delete<void>('/weigh-ins/${isoDate(day)}'));

  Future<StepHistory> steps({int days = 14}) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>(
      '/steps',
      queryParameters: {'days': days},
    );
    return StepHistory.fromJson(r.data!);
  });

  Future<void> logSteps(DateTime day, int steps) => guardApi(
    () => _dio.put<void>('/steps/${isoDate(day)}', data: {'steps': steps}),
  );

  Future<void> setStepGoal(int goal) => guardApi(
    () => _dio.put<void>('/steps/goal', data: {'daily_step_goal': goal}),
  );

  /// Sends what the phone's health app recorded. Days the user typed in
  /// themselves are kept as they are.
  Future<void> syncFromPhone({
    required Map<DateTime, int> steps,
    required Map<DateTime, double> weights,
  }) => guardApi(() async {
    List<Map<String, Object>> entries(Map<DateTime, num> byDay) => [
      for (final e in byDay.entries) {'date': isoDate(e.key), 'value': e.value},
    ];
    if (steps.isNotEmpty) {
      await _dio.post<void>('/steps/sync', data: {'entries': entries(steps)});
    }
    if (weights.isNotEmpty) {
      await _dio.post<void>(
        '/weigh-ins/sync',
        data: {'entries': entries(weights)},
      );
    }
  });

  Future<List<Milestone>> milestones() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/milestones');
    return (r.data!['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(Milestone.fromJson)
        .toList();
  });

  Future<Milestone> createMilestone(
    MilestoneType type,
    double target, {
    int? exerciseId,
  }) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/milestones',
      data: {
        'type': type.apiValue,
        'target': target,
        'exercise_id': ?exerciseId,
      },
    );
    return Milestone.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<void> deleteMilestone(int id) =>
      guardApi(() => _dio.delete<void>('/milestones/$id'));

  Future<CalendarMonth> month(DateTime month) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>(
      '/calendar',
      queryParameters: {'month': isoDate(month).substring(0, 7)},
    );
    return CalendarMonth.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  /// The address the phone's calendar app subscribes to.
  Future<Uri> calendarSubscription() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/calendar/link');
    return Uri.parse(
      (r.data!['data'] as Map<String, dynamic>)['webcal_url'] as String,
    );
  });
}
