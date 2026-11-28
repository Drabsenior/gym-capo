import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import 'body.dart';

/// Where a photo comes from. Behind an interface so tests don't need a camera.
abstract interface class PhotoSource {
  /// A path to a picked or taken photo, or null if the user backed out.
  Future<String?> pick({required bool camera});
}

class DevicePhotoSource implements PhotoSource {
  final _picker = ImagePicker();

  @override
  Future<String?> pick({required bool camera}) async {
    try {
      final file = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        // Shrunk on the phone first: quicker upload, and the server
        // re-encodes anyway.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.rear,
      );
      return file?.path;
    } catch (e) {
      debugPrint('PhotoSource: $e');
      return null;
    }
  }
}

class BodyRepository {
  BodyRepository(this._dio);

  final Dio _dio;

  /// Recently viewed photos, kept in memory so scrolling back doesn't
  /// download them again. Never written to the phone's disk. A map literal
  /// keeps insertion order, so the first key is the oldest.
  final _images = <int, Uint8List>{};
  static const _cacheSize = 40;

  Future<List<BodyPhoto>> photos() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/body-photos');
    return (r.data!['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(BodyPhoto.fromJson)
        .toList();
  });

  Future<BodyPhoto> upload(String path, Pose pose, DateTime takenOn) =>
      guardApi(() async {
        final r = await _dio.post<Map<String, dynamic>>(
          '/body-photos',
          data: FormData.fromMap({
            'photo': await MultipartFile.fromFile(path, filename: 'photo.jpg'),
            'pose': pose.apiValue,
            'taken_on': isoDate(takenOn),
          }),
          options: Options(sendTimeout: const Duration(seconds: 60)),
        );
        return BodyPhoto.fromJson(r.data!['data'] as Map<String, dynamic>);
      });

  /// The image, through the signed-in API client (the photo has no public URL).
  Future<Uint8List> image(int id) async {
    final cached = _images.remove(id);
    if (cached != null) return _images[id] = cached; // move to newest

    final bytes = await guardApi(() async {
      final r = await _dio.get<List<int>>(
        '/body-photos/$id/image',
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(r.data!);
    });
    _images[id] = bytes;
    if (_images.length > _cacheSize) _images.remove(_images.keys.first);
    return bytes;
  }

  Future<void> deletePhoto(int id) => guardApi(() async {
    await _dio.delete<void>('/body-photos/$id');
    _images.remove(id);
  });

  /// Forget everything in memory (sign-out).
  void clearCache() => _images.clear();

  Future<List<LifestyleChange>> changes() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/lifestyle-changes');
    return (r.data!['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(LifestyleChange.fromJson)
        .toList();
  });

  Future<void> addChange(
    ChangeKind kind,
    String name,
    DateTime startedOn, {
    String? dose,
  }) => guardApi(
    () => _dio.post<void>(
      '/lifestyle-changes',
      data: {
        'kind': kind.apiValue,
        'name': name,
        'dose': ?dose,
        'started_on': isoDate(startedOn),
      },
    ),
  );

  Future<void> stopChange(int id, DateTime on) => guardApi(
    () => _dio.patch<void>(
      '/lifestyle-changes/$id',
      data: {'stopped_on': isoDate(on)},
    ),
  );

  Future<void> deleteChange(int id) =>
      guardApi(() => _dio.delete<void>('/lifestyle-changes/$id'));
}
