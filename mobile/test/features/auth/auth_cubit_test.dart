import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/core/state/submit_cubit.dart';
import 'package:gym_capo/features/auth/data/user.dart';
import 'package:gym_capo/features/auth/logic/auth_cubit.dart';
import 'package:gym_capo/features/auth/logic/auth_form_cubit.dart';
import 'package:gym_capo/features/auth/logic/auth_state.dart';

import '../../helpers/fakes.dart';

void main() {
  group('AuthCubit', () {
    blocTest<AuthCubit, AuthState>(
      'restore with no saved session signs out',
      build: () => AuthCubit(FakeAuthRepository()),
      act: (cubit) => cubit.restore(),
      expect: () => [const AuthUnauthenticated()],
    );

    blocTest<AuthCubit, AuthState>(
      'restore with a saved session signs in',
      build: () => AuthCubit(FakeAuthRepository(savedUser: onboardedUser)),
      act: (cubit) => cubit.restore(),
      expect: () => [AuthAuthenticated(onboardedUser)],
    );

    late FakeAuthRepository repo;
    blocTest<AuthCubit, AuthState>(
      'a rejected token signs out',
      setUp: () => repo = FakeAuthRepository(),
      build: () => AuthCubit(repo),
      seed: () => AuthAuthenticated(onboardedUser),
      act: (_) => repo.expireSession(),
      expect: () => [const AuthUnauthenticated()],
    );

    blocTest<AuthCubit, AuthState>(
      'saving a profile updates the user and caches it',
      setUp: () => repo = FakeAuthRepository(),
      build: () => AuthCubit(repo),
      seed: () => const AuthAuthenticated(newUser),
      act: (cubit) => cubit.profileSaved(sampleProfile),
      expect: () => [AuthAuthenticated(onboardedUser)],
      verify: (_) => expect(repo.cached, onboardedUser),
    );

    blocTest<AuthCubit, AuthState>(
      'logout tells the server and signs out',
      setUp: () => repo = FakeAuthRepository(),
      build: () => AuthCubit(repo),
      seed: () => AuthAuthenticated(onboardedUser),
      act: (cubit) => cubit.logout(),
      expect: () => [const AuthUnauthenticated()],
      verify: (_) => expect(repo.logoutCalls, 1),
    );
  });

  group('AuthFormCubit', () {
    blocTest<AuthFormCubit, SubmitState<User>>(
      'a successful login goes busy then succeeds',
      build: () => AuthFormCubit(FakeAuthRepository(loginResult: newUser)),
      act: (cubit) => cubit.login(phone: '+251912345678', pin: '258036'),
      expect: () => [
        const SubmitInProgress<User>(),
        const SubmitSuccess<User>(newUser),
      ],
    );

    const wrong = ApiException(
      "That phone number and PIN don't match.",
      statusCode: 422,
      fieldErrors: {'pin': "That phone number and PIN don't match."},
    );

    blocTest<AuthFormCubit, SubmitState<User>>(
      'a failed login exposes the field errors',
      build: () => AuthFormCubit(FakeAuthRepository(loginError: wrong)),
      act: (cubit) => cubit.login(phone: '+251912345678', pin: '258036'),
      expect: () => [
        const SubmitInProgress<User>(),
        const SubmitFailure<User>(wrong),
      ],
      verify: (cubit) =>
          expect(cubit.fieldErrors['pin'], contains("don't match")),
    );
  });
}
