import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'scan.dart';

/// The camera features. The photo goes up, an answer comes back; the
/// server doesn't keep the photo.
class ScanRepository {
  ScanRepository(this._dio);

  final Dio _dio;

  // A vision model can take a while on a slow connection.
  static final _slow = Options(
    sendTimeout: const Duration(seconds: 60),
    receiveTimeout: const Duration(seconds: 60),
  );

  Future<Map<String, dynamic>> _upload(String endpoint, String path) async {
    final r = await _dio.post<Map<String, dynamic>>(
      endpoint,
      data: FormData.fromMap({
        'photo': await MultipartFile.fromFile(path, filename: 'photo.jpg'),
      }),
      options: _slow,
    );
    return r.data!['data'] as Map<String, dynamic>;
  }

  Future<EquipmentScan> scanEquipment(String path) => guardApi(
    () async => EquipmentScan.fromJson(await _upload('/scan/equipment', path)),
  );

  Future<MealScan> scanMeal(String path) => guardApi(
    () async => MealScan.fromJson(await _upload('/scan/meal', path)),
  );

  Future<List<EquipmentBrief>> equipmentList() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/equipment');
    return (r.data!['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(EquipmentBrief.fromJson)
        .toList();
  });

  Future<EquipmentDetail> equipment(String key) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/equipment/$key');
    return EquipmentDetail.fromJson(r.data!['data'] as Map<String, dynamic>);
  });
}
