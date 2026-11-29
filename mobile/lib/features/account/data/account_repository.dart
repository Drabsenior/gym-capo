import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/network/api_exception.dart';

/// Principle 3 on the phone: take a copy of everything, or delete it all.
class AccountRepository {
  AccountRepository(this._dio);

  final Dio _dio;

  /// Downloads the export zip to a temp file and returns its path.
  Future<String> export() => guardApi(() async {
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/gym-capo-export.zip';
    await _dio.download(
      '/me/export',
      path,
      options: Options(receiveTimeout: const Duration(minutes: 2)),
    );
    return path;
  });

  /// Deletes the account for good. The PIN guards against an unlocked phone.
  Future<void> delete(String pin) =>
      guardApi(() => _dio.delete<void>('/me', data: {'pin': pin}));
}

/// Hands a file to the phone's share sheet (save to Files, AirDrop, email…).
/// An interface so tests don't open a real share sheet.
abstract class FileSharer {
  Future<void> share(String path, {required String subject});
}

class SystemFileSharer implements FileSharer {
  const SystemFileSharer();

  @override
  Future<void> share(String path, {required String subject}) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], subject: subject),
    );
    // The share sheet has its own copy now; ours was unencrypted health data.
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
