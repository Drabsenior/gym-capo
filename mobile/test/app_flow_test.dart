import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/home/ui/home_page.dart';
import 'package:gym_capo/features/profile/data/profile.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/trainer_fakes.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeProfileRepository? profile,
}) => pumpGymCapo(tester, auth: auth, profile: profile);

/// "Edit profile" sits below the fold on a phone-sized screen: scroll until
/// it is built, bring it fully on screen, then tap.
Future<void> _openEditProfile(WidgetTester tester) async {
  final button = find.text('Edit profile');
  await tester.scrollUntilVisible(
    button,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

const _wrongPin = ApiException(
  "That phone number and PIN don't match.",
  statusCode: 422,
  fieldErrors: {'pin': "That phone number and PIN don't match."},
);

void main() {
  testWidgets('signed out: opens on the welcome screen', (tester) async {
    await _pumpApp(tester, auth: FakeAuthRepository());

    expect(find.text('The coach that never skips leg day.'), findsOneWidget);
  });

  group('sign in', () {
    Future<void> enterPhone(WidgetTester tester) async {
      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();
      await typeOnPad(tester, '0912345678');
      expect(find.text('912 345 678'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }

    testWidgets('phone then PIN, without a profile, leads to onboarding', (
      tester,
    ) async {
      final auth = FakeAuthRepository(loginResult: newUser);
      await _pumpApp(tester, auth: auth);

      await enterPhone(tester);
      await typeOnPad(tester, '258036');

      expect(auth.lastPhone, '+251912345678');
      expect(auth.lastPin, '258036');
      expect(find.text("Hey Abel! Let's get to know you"), findsOneWidget);
    });

    testWidgets('a wrong PIN shows the error and stays on the PIN step', (
      tester,
    ) async {
      await _pumpApp(tester, auth: FakeAuthRepository(loginError: _wrongPin));

      await enterPhone(tester);
      await typeOnPad(tester, '000001');

      expect(
        find.text("That phone number and PIN don't match."),
        findsOneWidget,
      );
      expect(find.text('Enter your PIN'), findsOneWidget);
    });
  });

  testWidgets('sign up: name, phone, PIN twice (a mismatch asks again)', (
    tester,
  ) async {
    final auth = FakeAuthRepository(loginResult: newUser);
    await _pumpApp(tester, auth: auth);

    await tester.tap(find.text("Let's get started"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup_name')), 'Abel');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await typeOnPad(tester, '912345678');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await typeOnPad(tester, '258036');
    await typeOnPad(tester, '258037');
    expect(find.textContaining("Those didn't match"), findsOneWidget);

    await typeOnPad(tester, '258036');
    await typeOnPad(tester, '258036');

    expect(auth.registeredName, 'Abel');
    expect(auth.lastPhone, '+251912345678');
    expect(find.text("Hey Abel! Let's get to know you"), findsOneWidget);
  });

  testWidgets('a trainer signs up with one tap more and skips onboarding', (
    tester,
  ) async {
    final auth = FakeAuthRepository(loginResult: trainerUser);
    await _pumpApp(tester, auth: auth);

    await tester.tap(find.text("Let's get started"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup_name')), 'Selam');
    await tester.tap(find.text('📋 I coach people'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('What do your clients call you?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '911000001');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '258036');
    await typeOnPad(tester, '258036');

    expect(auth.registeredAsTrainer, isTrue);
    expect(find.text('Your clients'), findsOneWidget); // not the body profile
  });

  testWidgets('onboarding with taps only saves a profile and lands home', (
    tester,
  ) async {
    final profile = FakeProfileRepository();
    await _pumpApp(
      tester,
      auth: FakeAuthRepository(savedUser: newUser),
      profile: profile,
    );

    await tester.tap(find.text('Male'));
    await waitForAutoAdvance(tester);
    expect(find.text("When's your birthday?"), findsOneWidget);

    await tester.tap(find.text('Continue')); // birthday wheel default
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ruler_plus'))); // 171 cm
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue')); // weight 70 kg
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lose fat'));
    await waitForAutoAdvance(tester);
    expect(find.text('5 kg to go. One rep at a time.'), findsOneWidget);
    await tester.tap(find.text('Set target'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beginner'));
    await waitForAutoAdvance(tester);
    await tester.tap(find.byKey(const Key('day_6'))); // add Saturday
    await tester.pump();
    await tester.tap(find.text("Let's go 💪"));
    await tester.pumpAndSettle();

    final saved = profile.lastSaved!;
    expect(saved.sex, Sex.male);
    expect(saved.heightCm, 171);
    expect(saved.startWeightKg, 70);
    expect(saved.targetWeightKg, 65);
    expect(saved.goal, Goal.loseFat);
    expect(saved.trainingDays, [1, 3, 5, 6]);
    expect(find.text('Hey Abel 👋'), findsOneWidget);
  });

  testWidgets('a saved session with a profile opens on home', (tester) async {
    await _pumpApp(tester, auth: FakeAuthRepository(savedUser: onboardedUser));

    expect(find.text('Hey Abel 👋'), findsOneWidget);
    expect(find.text('Lose fat'), findsOneWidget);
    expect(find.text('🗓️ 3 days a week'), findsOneWidget);
  });

  testWidgets('editing the profile saves and returns home', (tester) async {
    final profile = FakeProfileRepository();
    await _pumpApp(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      profile: profile,
    );

    await _openEditProfile(tester);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(profile.lastSaved?.heightCm, 178);
    expect(profile.lastSaved?.trainingDays, [1, 3, 5]);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text("Let's get to know you"), findsNothing);
  });

  testWidgets("a server error opens the step it's about", (tester) async {
    const message =
        'That target is below a healthy weight for your height. Choose 59 kg or more.';
    await _pumpApp(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      profile: FakeProfileRepository(
        error: const ApiException(
          message,
          statusCode: 422,
          fieldErrors: {'target_weight_kg': message},
        ),
      ),
    );

    await _openEditProfile(tester);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Got a target weight?'), findsOneWidget);
    expect(find.text(message), findsOneWidget);
  });

  testWidgets('signing out returns to the welcome screen', (tester) async {
    final auth = FakeAuthRepository(savedUser: onboardedUser);
    await _pumpApp(tester, auth: auth);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();

    expect(auth.logoutCalls, 1);
    expect(find.text('The coach that never skips leg day.'), findsOneWidget);
  });
}
