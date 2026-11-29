// End-to-end: video import → routine → workout, and the weekly review,
// against the real API (and whatever model it's set up with: Gemini or the
// scripted stand-in). Needs `sail up -d` and `sail artisan db:seed`:
//   flutter test integration_test/phase7_flow_test.dart -d "iPhone 16e"
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('import a workout, start it, then read the week', (tester) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();

    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000000');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await dismissCelebrations(tester);

    // If an earlier run left a workout going, clear it first.
    await tapText(tester, 'Train');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    if (find.byTooltip('Workout options').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Workout options'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Discard workout');
      await tapText(tester, 'Discard');
    }

    // A post whose caption lists the workout.
    await tester.ensureVisible(find.byKey(const Key('import_workout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import_workout')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('import_url')),
      'https://www.instagram.com/p/C0gymcapo1/',
    );
    await tapText(tester, '+ Add the caption (helps a lot)');
    await tester.enterText(
      find.byKey(const Key('import_caption')),
      'Leg day finisher 🔥 3 rounds: 12 goblet squats, 10 walking lunges each leg, 15 calf raises. Rest 60s',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await snap(tester, '90-import-input');
    await tester.tap(find.byKey(const Key('import_go')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('save_routine')).evaluate().isNotEmpty ||
          find.byKey(const Key('not_a_workout')).evaluate().isNotEmpty ||
          find.byKey(const Key('import_error')).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
    );
    expect(find.byKey(const Key('save_routine')), findsOneWidget);
    await snap(tester, '91-import-draft');

    // Lines the library couldn't match are removed (the user would pick one).
    while (find.text('Pick an exercise').evaluate().isNotEmpty) {
      final card = find.ancestor(
        of: find.text('Pick an exercise').first,
        matching: find.byType(Card),
      );
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('Remove')),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('save_routine')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byKey(const Key('routine_saved')), findsOneWidget);
    await snap(tester, '92-routine-saved');

    await tester.tap(find.byKey(const Key('start_routine_now')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.textContaining('Up next from'), findsOneWidget);
    await snap(tester, '93-up-next');
    final chip = find.byWidgetPredicate(
      (w) =>
          w is ActionChip &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('up_next_'),
    );
    await tester.tap(chip.first);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '94-first-added');

    // Leave the demo account as it was: no half-done workout.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Workout options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Discard workout');
    await tapText(tester, 'Discard');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await scrollTo(tester, find.text('Your routines'));
    expect(find.textContaining('Leg Day Finisher'), findsWidgets);
    await snap(tester, '95-train-routines');

    // The week in review.
    await tapText(tester, 'Home');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await scrollTo(tester, find.byKey(const Key('home_review_card')));
    await tester.tap(find.byKey(const Key('home_review_card')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('review_summary')).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
    );
    await snap(tester, '96-review');
    await scrollTo(tester, find.text('👟  Steps'));
    await snap(tester, '97-review-numbers');
  });
}
