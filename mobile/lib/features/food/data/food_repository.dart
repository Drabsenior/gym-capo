import 'package:dio/dio.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import 'food.dart';

class FoodRepository {
  FoodRepository(this._dio);

  final Dio _dio;

  FoodDayLog _day(Response<Map<String, dynamic>> r) =>
      FoodDayLog.fromJson(r.data!['data'] as Map<String, dynamic>);

  Future<Catalog> catalog() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/foods');
    return Catalog(
      (r.data!['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(FoodItem.fromJson)
          .toList(),
      (r.data!['recent'] as List).cast<int>(),
    );
  });

  Future<FoodDayLog> day(DateTime date) => guardApi(
    () async => _day(
      await _dio.get('/food-log', queryParameters: {'date': isoDate(date)}),
    ),
  );

  Future<FoodDayLog> log(DateTime date, FoodChoice choice) => guardApi(
    () async => _day(
      await _dio.post(
        '/food-log',
        data: {'date': isoDate(date), ...choice.toJson()},
      ),
    ),
  );

  /// Several foods into one meal at once (a checked meal scan).
  Future<FoodDayLog> logMany(
    DateTime date,
    Meal meal,
    List<FoodChoice> items,
  ) => guardApi(
    () async => _day(
      await _dio.post(
        '/food-log/batch',
        data: {
          'date': isoDate(date),
          'meal': meal.apiValue,
          'items': [for (final i in items) i.toJson()..remove('meal')],
        },
      ),
    ),
  );

  Future<FoodDayLog> update(int id, FoodChoice choice) => guardApi(
    () async => _day(
      await _dio.patch(
        '/food-log/$id',
        data: choice.toJson()..remove('food_id'),
      ),
    ),
  );

  Future<FoodDayLog> delete(int id) =>
      guardApi(() async => _day(await _dio.delete('/food-log/$id')));
}
