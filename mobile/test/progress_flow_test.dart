import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/progress_fakes.dart';
import 'helpers/workout_fakes.dart';

void main() {
  Future<void> openTab(WidgetTester tester, String tab) async {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }

  // The page's own list. (The calendar grid scrolls too, so "the" scrollable
  // would be ambiguous.)
  Future<void> scrollTo(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        300,
        scrollable: find.byType(Scrollable).first,
      );

  testWidgets('Progress shows the trend, the pace, steps and milestones', (
    tester,
  ) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
    );
    await openTab(tester, 'Progress');

    expect(find.byKey(const Key('weight_trend')), findsOneWidget);
    expect(find.text('82.3 kg'), findsOneWidget);
    expect(find.text('−1.7 kg since start'), findsOneWidget);
    expect(find.text('On track'), findsOneWidget);
    await scrollTo(tester, find.text('3,200'));
    expect(find.text('3,200'), findsOneWidget);
    expect(find.text('🔥 1-day streak'), findsOneWidget);

    await scrollTo(tester, find.text('Bench Press 60 kg'));
    expect(find.textContaining('so close'), findsOneWidget);
    // No health app in tests, so no sync button.
    expect(find.byKey(const Key('health_sync')), findsNothing);
  });

  testWidgets('a weigh-in that reaches a milestone sets off the celebration', (
    tester,
  ) async {
    final notifier = FakeNotifier();
    final progress = FakeProgressRepository();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      progress: progress,
      notifier: notifier,
    );
    await openTab(tester, 'Progress');

    await tester.tap(find.text('Weigh in'));
    await tester.pumpAndSettle();
    // Prefilled with the latest weigh-in (82.0); step down to 79.9.
    for (var i = 0; i < 21; i++) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('weight_log_ruler')),
          matching: find.byKey(const Key('ruler_minus')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save weigh-in'));
    await tester.pumpAndSettle();

    expect(progress.weighIns[today], 79.9);
    expect(find.byKey(const Key('milestone_celebration')), findsOneWidget);
    expect(find.text('Reach 80 kg'), findsWidgets);
    expect(notifier.milestones, ['Reach 80 kg']);

    await tester.tap(find.text('Heck yes 🙌'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('milestone_celebration')), findsNothing);
    // It moved to the trophy shelf.
    await scrollTo(tester, find.text('Trophy shelf'));
    expect(find.textContaining('Reach 80 kg · 28 Nov'), findsOneWidget);
  });

  testWidgets('a new milestone is two taps and a drag', (tester) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
    );
    await openTab(tester, 'Progress');

    await scrollTo(tester, find.text('New'));
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show up'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ruler_plus')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set milestone 🎯'));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('Show up 26'));
    expect(find.text('Show up 26'), findsOneWidget);
  });

  testWidgets('Calendar shows the month and what happened each day', (
    tester,
  ) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
    );
    await openTab(tester, 'Calendar');

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('🏋️ 1 workout'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day_2026-11-24')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Push day'));
    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('Reach 83 kg'), findsOneWidget);
    expect(find.text('⚖️  82.4 kg'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
  });
}
