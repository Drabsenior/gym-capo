// End-to-end: a whole gym session against the real API, as the seeded demo
// user (+251 911 000 000, PIN 258036). Needs `sail up -d`, a seeded
// database and the wger import, then:
//   flutter test integration_test/workout_flow_test.dart -d "iPhone 16e"
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('log a full workout against the real API', (tester) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();

    // Sign in as the demo user.
    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000000');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '20-home');

    await tapText(tester, 'Train');
    // A previous run may have left a workout open; start fresh.
    if (find.text('WORKOUT IN PROGRESS').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Workout options'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Discard workout');
      await tapText(tester, 'Discard');
    }
    await snap(tester, '21-train');
    await tapText(tester, 'Start workout');

    // Pick Bench Press from the real wger library.
    await tapText(tester, 'Add your first exercise');
    await snap(tester, '22-picker');
    await tester.enterText(find.byType(TextField).first, 'bench press');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '23-search');
    await tapText(tester, 'Bench Press');
    await tapText(tester, 'Wide grip');
    await snap(tester, '24-setup');
    await tapText(tester, 'Add to workout');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '25-card');

    // Set 1: drag the weight ruler up from the default.
    await tapText(tester, 'Log set');
    final weightRuler = find.descendant(
      of: find.byKey(const Key('weight_ruler')),
      matching: find.byType(ListView),
    );
    await tester.fling(weightRuler, const Offset(-300, 0), 800);
    await tester.pumpAndSettle();
    await snap(tester, '26-log-sheet');
    await tapText(tester, 'Log set 💪');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '27-resting');

    // Set 2 straight away.
    await tapText(tester, 'Skip');
    await tapText(tester, 'Log set');
    await tapText(tester, 'Log set 💪');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapText(tester, 'Skip');

    await tapText(tester, 'Done? Rate it');
    await snap(tester, '28-rate');
    await tapText(tester, 'Hard');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '29-rated');

    await tapText(tester, 'Finish workout 🏁');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    // A heavy enough bench may complete the demo's 60 kg milestone.
    await dismissCelebrations(tester);
    expect(find.text('Workout complete!'), findsOneWidget);
    await snap(tester, '30-summary');
    await tapText(tester, 'Done');

    await tapText(tester, 'Calendar');
    await tester.tap(find.byTooltip('All workouts'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '31-history');

    await tapText(tester, 'Train');
    await tapText(tester, 'Browse exercises');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '32-library');
    await tester.enterText(find.byType(TextField).first, 'bench press');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapText(tester, 'Bench Press');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '33-detail');
  });
}
