import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/features/body/data/body.dart';
import 'package:gym_capo/features/food/data/food.dart';

import 'helpers/app_harness.dart';
import 'helpers/body_fakes.dart';
import 'helpers/fakes.dart';

void main() {
  Future<void> openProgressLink(WidgetTester tester, String title) async {
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(title),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  testWidgets('log a food from the list, then fix the portion', (tester) async {
    final food = FakeFoodRepository();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      food: food,
    );

    await scrollAndTap(tester, find.byKey(const Key('home_food_card')));
    expect(find.text('Food log'), findsOneWidget);
    expect(find.text('0 of 2,080 · 2,080 left'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add_food')));
    await tester.pumpAndSettle();
    expect(find.text('🔁 Again?'), findsOneWidget); // recently eaten: tibs
    await tester.tap(find.byKey(const Key('food_Injera')).last);
    await tester.pumpAndSettle();
    expect(find.text('≈ 180 kcal · 6 g protein'), findsOneWidget);

    // One more serving: drag-free, with the + button (¼ each).
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('ruler_plus')));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
    expect(find.text('≈ 360 kcal · 12 g protein'), findsOneWidget);
    await tester.tap(find.textContaining('Add to'));
    await tester.pumpAndSettle();

    expect(food.entries.single.servings, 2);
    expect(find.text('360 of 2,080 · 1,720 left'), findsOneWidget);

    // Tap it to change it, then remove it.
    await tester.tap(find.text('Injera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove it'));
    await tester.pumpAndSettle();
    expect(food.entries, isEmpty);
  });

  testWidgets('something not in the list is a name and a guess', (
    tester,
  ) async {
    final food = FakeFoodRepository();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      food: food,
    );
    await scrollAndTap(tester, find.byKey(const Key('home_food_card')));

    await tester.tap(find.byKey(const Key('add_food')));
    await tester.pumpAndSettle();
    // At the end of the food grid, below the "snap your plate" card.
    await tester.scrollUntilVisible(
      find.text('Not in the list? Add your own'),
      200,
      scrollable: find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    await scrollAndTap(tester, find.text('Not in the list? Add your own'));
    await tester.enterText(
      find.byKey(const Key('custom_food_name')),
      "Mum's cake",
    );
    await tester.tap(find.text('Add it'));
    await tester.pumpAndSettle();

    expect(food.entries.single.name, "Mum's cake");
    expect(food.entries.single.kcal, 300);
    expect(find.text("Mum's cake"), findsOneWidget);
  });

  testWidgets('compare two private photos side by side and with the slider', (
    tester,
  ) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
    );
    await openProgressLink(tester, 'Body photos');

    expect(find.textContaining('never shown to the AI'), findsOneWidget);
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('photo_1')));
    await tester.tap(find.byKey(const Key('photo_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compare_go')));
    await tester.pumpAndSettle();

    expect(find.text('56 days apart · −2.5 kg'), findsOneWidget);
    await tester.tap(find.text('Slider'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('compare_slider')),
      const Offset(-100, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Before'), findsOneWidget);
  });

  testWidgets('adding a photo picks it and uploads it straight away', (
    tester,
  ) async {
    final body = FakeBodyRepository();
    final photos = FakePhotoSource();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      body: body,
      photos: photos,
    );
    await openProgressLink(tester, 'Body photos');

    await tester.tap(find.byKey(const Key('add_photo')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('🚶 Side').last,
    ); // the sheet's, not the filter's
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.text('Take photo'));

    expect(photos.asked, [true]);
    expect(body.uploads.single.$2, Pose.side);
    expect(find.byKey(const Key('photo_3')), findsOneWidget);
  });

  testWidgets('start and stop supplements and diet changes', (tester) async {
    final body = FakeBodyRepository();
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      body: body,
    );
    await openProgressLink(tester, 'Supplements & diet');

    expect(find.text('Creatine · 5 g a day'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stop_1')));
    await tester.pumpAndSettle();
    expect(find.text('Before'), findsOneWidget);
    expect(body.changesList.single.active, isFalse);

    await tester.tap(find.byKey(const Key('add_change')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diet change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tsom (fasting)'));
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.text('Save'));

    expect(body.changesList.first.name, 'Tsom (fasting)');
    expect(body.changesList.first.kind, ChangeKind.diet);
    expect(find.text('Now'), findsOneWidget);
  });

  test('meals default to the time of day', () {
    expect(Meal.forHour(7), Meal.breakfast);
    expect(Meal.forHour(13), Meal.lunch);
    expect(Meal.forHour(19), Meal.dinner);
    expect(Meal.forHour(23), Meal.snack);
  });
}
