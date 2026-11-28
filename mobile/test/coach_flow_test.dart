import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_harness.dart';
import 'helpers/coach_fakes.dart';
import 'helpers/fakes.dart';
import 'helpers/workout_fakes.dart';

void main() {
  testWidgets(
    'one tap on a suggestion asks the coach, and the answer streams in',
    (tester) async {
      final coach = FakeCoachRepository()..gate = Completer<void>();
      await pumpGymCapo(
        tester,
        auth: FakeAuthRepository(savedUser: onboardedUser),
        coach: coach,
      );

      await tester.tap(find.text('Coach'));
      await tester.pumpAndSettle();
      expect(find.text('Ask me about your training'), findsOneWidget);
      expect(find.text('🧪 Practice'), findsOneWidget);

      await tester.tap(find.text("How's my bench progressing? 🏋️"));
      await tester.pump();
      await tester.pump();
      expect(find.text('🔎 Looking at your Bench Press'), findsOneWidget);
      expect(find.byKey(const Key('coach_typing')), findsOneWidget);

      coach.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coach_typing')), findsNothing);
      expect(
        find.text('Bench Press: going up 📈. 60 kg × 8 to 65 kg × 6, up 5 kg.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('typed questions work too, and red flags look different', (
    tester,
  ) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
    );
    await tester.tap(find.text('Coach'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('coach_input')),
      'I get chest pain when I squat',
    );
    await tester.tap(find.byKey(const Key('coach_send')));
    await tester.pumpAndSettle();

    expect(find.text('💜 Safety first'), findsOneWidget);
    expect(find.textContaining('doctor'), findsOneWidget);
    expect(find.text('I get chest pain when I squat'), findsOneWidget);
  });

  testWidgets("Home shows today's plan and asks the coach why", (tester) async {
    final coach = FakeCoachRepository();
    final notifier = FakeNotifier();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      coach: coach,
      notifier: notifier,
    );

    expect(find.text("TODAY'S PLAN"), findsOneWidget);
    expect(find.text('Push day 💪'), findsOneWidget);
    expect(find.text('• Bench Press  3 × 8 · 62.5 kg'), findsOneWidget);
    expect(find.text('• Dips  3 × 10'), findsOneWidget);
    // The morning reminder is set on sign-in.
    expect(notifier.dailyReminders, 1);

    await scrollAndTap(tester, find.text('Why this plan? Ask the coach 💬'));
    expect(coach.sent, ['What should I do today?']);
    expect(find.text('Today is Push day 💪'), findsOneWidget);
  });
}
