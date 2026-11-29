import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../profile/data/profile.dart';
import '../data/auth_repository.dart';
import '../data/user.dart';
import 'auth_state.dart';

/// The app-wide session. Lives for the whole app; screens read it, and the
/// router redirects whenever it changes.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repository) : super(const AuthUnknown()) {
    _expiredSubscription = _repository.sessionExpired.listen(
      (_) => emit(const AuthUnauthenticated()),
    );
  }

  final AuthRepository _repository;
  late final StreamSubscription<void> _expiredSubscription;

  Future<void> restore() async {
    User? user;
    try {
      user = await _repository.restoreSession();
    } catch (_) {
      user = null; // unreadable storage etc.: start signed out
    }
    if (isClosed) return;
    emit(user == null ? const AuthUnauthenticated() : AuthAuthenticated(user));
  }

  void signedIn(User user) => emit(AuthAuthenticated(user));

  Future<void> profileSaved(Profile profile) async {
    final current = state;
    if (current is! AuthAuthenticated) return;
    final user = current.user.copyWith(profile: profile);
    emit(AuthAuthenticated(user));
    await _repository.cacheUser(user);
  }

  Future<void> logout() async {
    await _repository.logout();
    emit(const AuthUnauthenticated());
  }

  /// After deleting the account: no server call (the token is gone too).
  Future<void> accountDeleted() async {
    await _repository.forget();
    emit(const AuthUnauthenticated());
  }

  @override
  Future<void> close() {
    _expiredSubscription.cancel();
    return super.close();
  }
}
