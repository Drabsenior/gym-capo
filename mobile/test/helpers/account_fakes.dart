import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/account/data/account_repository.dart';

class FakeAccountRepository implements AccountRepository {
  int exports = 0;
  final deletes = <String>[];
  String correctPin = '258036';

  @override
  Future<String> export() async {
    exports++;
    return '/tmp/gym-capo-export.zip';
  }

  @override
  Future<void> delete(String pin) async {
    deletes.add(pin);
    if (pin != correctPin) {
      throw const ApiException(
        'Please fix the highlighted fields.',
        statusCode: 422,
        fieldErrors: {'pin': "That PIN isn't right, so nothing was deleted."},
      );
    }
  }
}

class FakeFileSharer implements FileSharer {
  final shared = <String>[];

  @override
  Future<void> share(String path, {required String subject}) async =>
      shared.add(path);
}
