import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'routine.dart';

class RoutineRepository {
  RoutineRepository(this._dio);

  final Dio _dio;

  // Watching a video takes the AI a while.
  static final _slow = Options(
    sendTimeout: const Duration(seconds: 120),
    receiveTimeout: const Duration(seconds: 180),
  );

  Future<ImportDraft> importLink(String url, {String? caption}) =>
      guardApi(() async {
        final r = await _dio.post<Map<String, dynamic>>(
          '/imports/link',
          data: {'url': url, 'caption': ?caption},
          options: _slow,
        );
        return ImportDraft.fromJson(r.data!['data'] as Map<String, dynamic>);
      });

  Future<ImportDraft> importVideo(String path) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/imports/video',
      data: FormData.fromMap({
        'video': await MultipartFile.fromFile(
          path,
          filename: path.toLowerCase().endsWith('.mov')
              ? 'video.mov'
              : 'video.mp4',
        ),
      }),
      options: _slow,
    );
    return ImportDraft.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<Routine> save(ImportDraft draft) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/routines',
      data: draft.toJson(),
    );
    return Routine.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<List<Routine>> list() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/routines');
    return (r.data!['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(Routine.fromJson)
        .toList();
  });

  Future<void> delete(int id) =>
      guardApi(() => _dio.delete<void>('/routines/$id'));

  /// Starts a workout from the routine (the app then loads it as active).
  Future<void> start(int id) =>
      guardApi(() => _dio.post<void>('/routines/$id/start'));
}
