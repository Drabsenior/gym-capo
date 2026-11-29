import '../../../core/state/submit_cubit.dart';
import '../data/auth_repository.dart';
import '../data/user.dart';

/// Drives the sign-in and sign-up screens. Only knows whether the submit is
/// running, worked, or failed; the session itself belongs to AuthCubit.
class AuthFormCubit extends SubmitCubit<User> {
  AuthFormCubit(this._repository);

  final AuthRepository _repository;

  Future<void> login({required String phone, required String pin}) =>
      run(() => _repository.login(phone: phone, pin: pin));

  Future<void> register({
    required String name,
    required String phone,
    required String pin,
    bool trainer = false,
  }) => run(
    () => _repository.register(
      name: name,
      phone: phone,
      pin: pin,
      trainer: trainer,
    ),
  );
}
