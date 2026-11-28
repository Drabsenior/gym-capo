import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/notifications/notifier.dart';

/// Prints a marker and pauses so the runner script can screenshot it.
Future<void> snap(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  // ignore: avoid_print
  print('SNAP:$name');
  await Future<void>.delayed(const Duration(milliseconds: 1500));
}

Future<void> typeOnPad(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(find.byKey(Key('pad_$d')));
    await tester.pump(const Duration(milliseconds: 60));
  }
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

/// The real notifier, minus the iOS permission dialog, which would sit on
/// top of every screenshot.
class NoPromptNotifier extends LocalNotifier {
  @override
  Future<void> requestPermission() async {}
}

/// Choice cards move on by themselves after a short pause.
Future<void> tapCard(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

/// Taps away any milestone celebrations on screen (there can be several).
Future<void> dismissCelebrations(WidgetTester tester) async {
  while (find.byKey(const Key('milestone_celebration')).evaluate().isNotEmpty) {
    await tester.tap(find.text('Heck yes 🙌'));
    await tester.pumpAndSettle();
  }
}

/// Scrolls the current page's list until [finder] is on screen.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}
