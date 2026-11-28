import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/scan/data/scan.dart';

import 'helpers/app_harness.dart';
import 'helpers/body_fakes.dart';
import 'helpers/fakes.dart';
import 'helpers/scan_fakes.dart';

void main() {
  Future<void> scanMachine(
    WidgetTester tester, {
    FakeScanRepository? scan,
    FakePhotoSource? photos,
  }) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      scan: scan,
      photos: photos,
    );
    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scan_machine')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scan_camera')));
    await tester.pumpAndSettle();
  }

  group('machine scan', () {
    testWidgets('a recognised machine shows our how-to and its exercises', (
      tester,
    ) async {
      final scan = FakeScanRepository();
      final photos = FakePhotoSource();
      await scanMachine(tester, scan: scan, photos: photos);

      expect(photos.asked, [true]); // the camera, not the library
      expect(scan.scanned, ['/tmp/me.jpg']);
      expect(find.byKey(const Key('equipment_name')), findsOneWidget);
      expect(find.text('Leg press'), findsOneWidget);
      expect(find.text('Pretty sure'), findsOneWidget);
      expect(find.text('👀 A plate-loaded sled at 45°.'), findsOneWidget);
      expect(find.text('Sit with your back flat.'), findsOneWidget);
      expect(find.byKey(const Key('demo_badge')), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Exercises on it'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text("• Don't lock your knees."), findsOneWidget);
      expect(find.text('Leg Press'), findsOneWidget);
    });

    testWidgets('when unsure it asks, and the answer fills in the how-to', (
      tester,
    ) async {
      await scanMachine(
        tester,
        scan: FakeScanRepository(equipmentResult: unsureScan),
      );

      expect(find.byKey(const Key('not_sure')), findsOneWidget);
      expect(find.byKey(const Key('demo_badge')), findsOneWidget);
      await tester.tap(find.byKey(const Key('maybe_hack_squat')));
      await tester.pumpAndSettle();

      expect(find.text('Hack squat machine'), findsOneWidget);
      expect(find.text('You picked it'), findsOneWidget);
      expect(find.text('Sit with your back flat.'), findsOneWidget);
    });

    testWidgets('or the machine can be picked from the full list', (
      tester,
    ) async {
      await scanMachine(
        tester,
        scan: FakeScanRepository(equipmentResult: unsureScan),
      );

      await tester.tap(find.text('Pick it from the list'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Leg press'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('equipment_name')), findsOneWidget);
      expect(find.text('Leg press'), findsOneWidget);
    });

    testWidgets('a busy AI says so, and trying again works', (tester) async {
      final scan = FakeScanRepository(
        error: const ApiException(
          'The AI is catching its breath. Try again in a minute.',
          statusCode: 429,
          reason: 'busy',
        ),
      );
      await scanMachine(tester, scan: scan);

      expect(
        find.text('The AI is catching its breath. Try again in a minute.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Leg press'), findsOneWidget);
    });

    testWidgets('after the daily limit there is nothing to retry', (
      tester,
    ) async {
      await scanMachine(
        tester,
        scan: FakeScanRepository(
          error: const ApiException(
            "That's a lot of scanning for one day.",
            statusCode: 429,
            reason: 'daily_limit',
          ),
        ),
      );

      expect(find.byKey(const Key('scan_error')), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Use another photo'), findsNothing);
    });

    testWidgets('backing out of the camera scans nothing', (tester) async {
      final scan = FakeScanRepository();
      await scanMachine(
        tester,
        scan: scan,
        photos: FakePhotoSource(path: null),
      );

      expect(scan.scanned, isEmpty);
      expect(find.byKey(const Key('scan_machine')), findsOneWidget);
    });
  });

  group('meal scan', () {
    Future<void> snapPlate(
      WidgetTester tester, {
      required FakeFoodRepository food,
      FakeScanRepository? scan,
    }) async {
      await pumpGymCapo(
        tester,
        auth: FakeAuthRepository(savedUser: onboardedUser),
        food: food,
        scan: scan,
      );
      await scrollAndTap(tester, find.byKey(const Key('home_food_card')));
      await tester.tap(find.byKey(const Key('add_food')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('snap_plate')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan_library')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'check the found foods, fix a portion, log only what is yours',
      (tester) async {
        final food = FakeFoodRepository();
        await snapPlate(tester, food: food);

        expect(find.text('Found 2 things'), findsOneWidget);
        expect(find.byKey(const Key('draft_kcal_Injera')), findsOneWidget);
        expect(find.text('360 kcal · 12 g protein'), findsOneWidget);
        expect(find.text('320 kcal · AI guess 🤖'), findsOneWidget);
        expect(find.text('≈ 680 kcal · 16 g protein'), findsOneWidget);

        // A quarter more injera, and the juice wasn't mine.
        await tester.tap(find.byKey(const Key('more_Injera')));
        await tester.pumpAndSettle();
        expect(find.text('2¼×'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('draft_Avocado juice')),
            matching: find.byType(Checkbox),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('≈ 405 kcal · 14 g protein'), findsOneWidget);

        await tester.tap(find.byKey(const Key('log_scanned_meal')));
        await tester.pumpAndSettle();

        // Sent as a catalog food and a portion; the server does the maths.
        final sent = food.batches.single.single;
        expect([sent.foodId, sent.servings, sent.kcal], [1, 2.25, null]);
        expect(find.text('Food log'), findsOneWidget);
        expect(find.text('405 of 2,080 · 1,675 left'), findsOneWidget);
      },
    );

    testWidgets('a photo without food logs nothing', (tester) async {
      final food = FakeFoodRepository();
      await snapPlate(
        tester,
        food: food,
        scan: FakeScanRepository(
          mealResult: const MealScan(
            isFood: false,
            confidence: Confidence.high,
            items: [],
            model: 'gemini-3.5-flash-lite',
          ),
        ),
      );

      expect(find.byKey(const Key('no_food')), findsOneWidget);
      expect(find.byKey(const Key('log_scanned_meal')), findsNothing);
      expect(food.entries, isEmpty);
    });
  });
}
