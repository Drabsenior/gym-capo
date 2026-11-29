import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';

/// Where a video comes from. Behind an interface so tests don't need a camera.
abstract interface class VideoSource {
  Future<String?> pick({required bool camera});
}

class DeviceVideoSource implements VideoSource {
  final _picker = ImagePicker();

  @override
  Future<String?> pick({required bool camera}) async {
    try {
      final file = await _picker.pickVideo(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
        preferredCameraDevice: CameraDevice.rear,
      );
      return file?.path;
    } catch (e) {
      debugPrint('VideoSource: $e');
      return null;
    }
  }
}

class FormFix extends Equatable {
  const FormFix(this.cue, this.why);
  final String cue;
  final String? why;

  @override
  List<Object?> get props => [cue, why];
}

class FormFeedback extends Equatable {
  const FormFeedback({
    required this.canSee,
    required this.good,
    required this.fixes,
    required this.stopSigns,
    required this.model,
    this.summary,
    this.repsSeen,
  });

  final bool canSee;
  final String? summary;
  final int? repsSeen;
  final List<String> good;
  final List<FormFix> fixes;
  final List<String> stopSigns;
  final String model;

  bool get isDemo => model == 'fake';

  factory FormFeedback.fromJson(Map<String, dynamic> j) => FormFeedback(
    canSee: j['can_see_exercise'] as bool,
    summary: j['summary'] as String?,
    repsSeen: j['reps_seen'] as int?,
    good: (j['good'] as List).cast<String>(),
    fixes: [
      for (final f in (j['fixes'] as List).cast<Map<String, dynamic>>())
        FormFix(f['cue'] as String, f['why'] as String?),
    ],
    stopSigns: (j['stop_signs'] as List).cast<String>(),
    model: j['model'] as String,
  );

  @override
  List<Object?> get props => [canSee, summary, good, fixes, stopSigns];
}

class FormCheckRepository {
  FormCheckRepository(this._dio);

  final Dio _dio;

  /// [consent] is the user's OK, asked for every time.
  Future<FormFeedback> check(
    String path,
    int exerciseId, {
    required bool consent,
  }) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/form-checks',
      data: FormData.fromMap({
        'video': await MultipartFile.fromFile(
          path,
          filename: path.toLowerCase().endsWith('.mov') ? 'set.mov' : 'set.mp4',
        ),
        'exercise_id': exerciseId,
        'consent': consent ? '1' : '0',
      }),
      options: Options(
        sendTimeout: const Duration(seconds: 120),
        receiveTimeout: const Duration(seconds: 180),
      ),
    );
    return FormFeedback.fromJson(r.data!['data'] as Map<String, dynamic>);
  });
}
