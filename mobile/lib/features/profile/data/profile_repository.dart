import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'profile.dart';

class ProfileRepository {
  ProfileRepository(this._dio);

  final Dio _dio;

  /// Creates the profile the first time, replaces it after that.
  Future<Profile> save(ProfileInput input) => guardApi(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/me/profile',
      data: input.toJson(),
    );
    return Profile.fromJson(response.data!['data'] as Map<String, dynamic>);
  });
}
