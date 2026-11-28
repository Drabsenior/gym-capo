import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/routing/app_router.dart';
import 'package:gym_capo/features/auth/logic/auth_state.dart';

import '../helpers/fakes.dart';

void main() {
  group('while the session is being checked', () {
    test('everything waits on the splash screen', () {
      expect(authRedirect(const AuthUnknown(), Routes.home), Routes.splash);
      expect(authRedirect(const AuthUnknown(), Routes.splash), isNull);
    });
  });

  group('signed out', () {
    const auth = AuthUnauthenticated();

    test('private screens send you to the welcome screen', () {
      expect(authRedirect(auth, Routes.home), Routes.welcome);
      expect(authRedirect(auth, Routes.onboarding), Routes.welcome);
      expect(authRedirect(auth, Routes.splash), Routes.welcome);
    });

    test('welcome, sign in, sign up and server status are open', () {
      expect(authRedirect(auth, Routes.welcome), isNull);
      expect(authRedirect(auth, Routes.login), isNull);
      expect(authRedirect(auth, Routes.register), isNull);
      expect(authRedirect(auth, Routes.status), isNull);
    });
  });

  group('signed in without a profile', () {
    const auth = AuthAuthenticated(newUser);

    test('must finish onboarding first', () {
      expect(authRedirect(auth, Routes.home), Routes.onboarding);
      expect(authRedirect(auth, Routes.login), Routes.onboarding);
      expect(authRedirect(auth, Routes.onboarding), isNull);
    });
  });

  group('signed in with a profile', () {
    final auth = AuthAuthenticated(onboardedUser);

    test('entry screens forward to home', () {
      for (final route in [
        Routes.splash,
        Routes.login,
        Routes.register,
        Routes.onboarding,
      ]) {
        expect(authRedirect(auth, route), Routes.home, reason: route);
      }
    });

    test('app screens are allowed', () {
      expect(authRedirect(auth, Routes.home), isNull);
      expect(authRedirect(auth, Routes.editProfile), isNull);
    });
  });
}
