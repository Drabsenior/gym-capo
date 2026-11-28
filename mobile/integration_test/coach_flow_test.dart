// End-to-end: the coach against the real API, as the demo user. Needs
// `sail up -d`, `sail artisan db:seed` and the wger import, then:
//   flutter test integration_test/coach_flow_test.dart -d "iPhone 16e"
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("ask the coach about the demo user's real training", (
    tester,
  ) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();

    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000000');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text("TODAY'S PLAN"), findsOneWidget);
    await snap(tester, '60-home-plan');

    await tapText(tester, 'Coach');
    await pumpUntil(tester, () => coachIdle(tester));
    // Start clean, so earlier runs don't fill the screen.
    await tester.tap(find.byTooltip('New chat'));
    await pumpUntil(
      tester,
      () => find.text('Ask me about your training').evaluate().isNotEmpty,
    );
    await snap(tester, '61-coach-empty');

    // The phase goal: "How's my bench progressing?" answered from real data.
    await tester.tap(find.text("How's my bench progressing? 🏋️"));
    await tester.pump(const Duration(milliseconds: 300));
    await snap(tester, '62-coach-looking');
    await pumpUntil(
      tester,
      () =>
          find.textContaining('one-rep max').evaluate().isNotEmpty &&
          coachIdle(tester),
    );
    expect(find.text('🔎 Looking at your Bench Press'), findsOneWidget);
    expect(find.textContaining('Bench Press: '), findsOneWidget);
    expect(find.textContaining('one-rep max'), findsOneWidget);
    await snap(tester, '63-coach-bench');

    await tester.enterText(
      find.byKey(const Key('coach_input')),
      'Am I on track with my weight?',
    );
    await tester.tap(find.byKey(const Key('coach_send')));
    await pumpUntil(
      tester,
      () =>
          find.textContaining('trend weight').evaluate().isNotEmpty &&
          coachIdle(tester),
    );
    await snap(tester, '64-coach-weight');

    await tester.enterText(
      find.byKey(const Key('coach_input')),
      'I get chest pain when I squat heavy',
    );
    await tester.tap(find.byKey(const Key('coach_send')));
    await pumpUntil(
      tester,
      () => find.text('💜 Safety first').evaluate().isNotEmpty,
    );
    await snap(tester, '65-coach-safety');
  });
}
