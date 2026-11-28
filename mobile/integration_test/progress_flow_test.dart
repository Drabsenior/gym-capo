// End-to-end: trackers, calendar and milestones against the real API.
// Needs `sail up -d`, `sail artisan db:seed` (the demo user with two months
// of history) and the wger import, then:
//   flutter test integration_test/progress_flow_test.dart -d "iPhone 16e"
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the demo user\'s charts, weigh-in and calendar', (tester) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();

    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000000');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tapText(tester, 'Progress');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byKey(const Key('weight_trend')), findsOneWidget);
    await snap(tester, '40-progress');

    await tapText(tester, 'Weigh in');
    await snap(tester, '41-weigh-in');
    await tapText(tester, 'Save weigh-in');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await dismissCelebrations(tester);

    await scrollTo(tester, find.byKey(const Key('steps_today')));
    await snap(tester, '42-steps');
    await scrollTo(tester, find.text('Trophy shelf'));
    await snap(tester, '43-milestones');

    await tapText(tester, 'Calendar');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '44-calendar');
    await tester.tap(find.byKey(const Key('day_2026-11-25')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.textContaining('sets ·').first);
    await snap(tester, '45-day');

    // Back to the top, where the export button is.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calendar_export')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Subscribe'), findsOneWidget);
    await snap(tester, '46-export');
  });

  testWidgets('a new user\'s first workout fires their first milestone', (
    tester,
  ) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();

    // Sign up with a fresh number and the quickest possible onboarding.
    final phone = '9${Random().nextInt(90000000) + 10000000}';
    await tapText(tester, "Let's get started");
    await tester.enterText(find.byKey(const Key('signup_name')), 'Mimi');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, phone);
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapCard(tester, 'Female');
    await tapText(tester, 'Continue'); // birthday
    await tapText(tester, 'Continue'); // height
    await tapText(tester, 'Continue'); // weight
    await tapCard(tester, 'Build muscle');
    await tapText(tester, 'Set target');
    await tapCard(tester, 'Beginner');
    await tapText(tester, "Let's go 💪");
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Milestone: finish 1 workout (the ruler starts at 25).
    await tapText(tester, 'Progress');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '50-new-progress');
    await scrollTo(tester, find.text('New'));
    await tapText(tester, 'New');
    await tapText(tester, 'Show up');
    for (var i = 0; i < 24; i++) {
      await tester.tap(find.byKey(const Key('ruler_minus')));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();
    await snap(tester, '51-new-milestone');
    await tapText(tester, 'Set milestone 🎯');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await scrollTo(tester, find.text('1 workout done'));

    // The first workout.
    await tapText(tester, 'Train');
    await tapText(tester, 'Start workout');
    await tapText(tester, 'Add your first exercise');
    await tester.enterText(find.byType(TextField).first, 'bench press');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapText(tester, 'Bench Press');
    await tapText(tester, 'Add to workout');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapText(tester, 'Log set');
    await tapText(tester, 'Log set 💪');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapText(tester, 'Skip');
    await tapText(tester, 'Finish workout 🏁');
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // The finish response carried the milestone; the app celebrates.
    expect(find.byKey(const Key('milestone_celebration')), findsOneWidget);
    expect(find.text('1 workout done'), findsWidgets);
    await snap(tester, '52-milestone');
    await dismissCelebrations(tester);
    await tapText(tester, 'Done');

    await tapText(tester, 'Calendar');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '53-calendar');
  });
}
