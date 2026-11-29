import 'package:dio/dio.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import 'review.dart';

class ReviewRepository {
  ReviewRepository(this._dio);

  final Dio _dio;

  /// The week holding [day] (this week when null). [fresh] rewrites it.
  Future<WeeklyReview> week({DateTime? day, bool fresh = false}) =>
      guardApi(() async {
        final r = await _dio.get<Map<String, dynamic>>(
          '/weekly-review',
          queryParameters: {
            'week': ?(day == null ? null : isoDate(day)),
            if (fresh) 'fresh': 1,
          },
          // The summary may be written by the AI on the way.
          options: Options(receiveTimeout: const Duration(seconds: 60)),
        );
        return WeeklyReview.fromJson(r.data!['data'] as Map<String, dynamic>);
      });
}
