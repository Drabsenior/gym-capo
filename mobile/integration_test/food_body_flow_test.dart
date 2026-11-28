// End-to-end: food log, supplements and private body photos against the
// real API, as the demo user. Needs `sail up -d` and `sail artisan db:seed`:
//   flutter test integration_test/food_body_flow_test.dart -d "iPhone 16e"
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:gym_capo/features/body/data/body_repository.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

/// The simulator has no camera, so this "camera" paints a stand-in picture
/// (a labelled gradient, not a person) and hands over its path.
class PaintedPhotoSource implements PhotoSource {
  var _count = 0;

  @override
  Future<String?> pick({required bool camera}) async {
    _count++;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = Size(900, 1600);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          _count == 1
              ? const [Color(0xFF6C3BFF), Color(0xFF0F0D23)]
              : const [Color(0xFFC8F31D), Color(0xFF6C3BFF)],
        ),
    );
    final label = TextPainter(
      text: TextSpan(
        text: _count == 1 ? 'Before' : 'After',
        style: const TextStyle(
          fontSize: 140,
          color: Colors.white,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      Offset((size.width - label.width) / 2, size.height / 2 - 80),
    );

    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(
      '${Directory.systemTemp.createTempSync().path}/photo$_count.png',
    );
    await file.writeAsBytes(png!.buffer.asUint8List());
    return file.path;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('food, supplements and private photos for the demo user', (
    tester,
  ) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(
      await buildApp(
        notifier: NoPromptNotifier(),
        photoSource: PaintedPhotoSource(),
      ),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000000');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Food: the seeded breakfast and lunch are already there.
    await tester.ensureVisible(find.byKey(const Key('home_food_card')));
    await tester.pumpAndSettle();
    await snap(tester, '70-home-food');
    await tester.tap(find.byKey(const Key('home_food_card')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Shiro wat'), findsOneWidget);
    await snap(tester, '71-food-log');

    await tester.tap(find.byKey(const Key('add_food')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.text('🇪🇹 Ethiopian'));
    await tester.pumpAndSettle();
    await snap(tester, '72-add-food');
    await tester.enterText(find.byKey(const Key('food_search')), 'tibs');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('food_Tibs')).last);
    await tester.pumpAndSettle();
    await snap(tester, '73-portion');
    await tapText(tester, 'Add to ${_mealNow()} 🍽️');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Tibs'), findsWidgets);
    await snap(tester, '74-food-added');
    await tester.pageBack();
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Supplements and diet.
    await tapText(tester, 'Progress');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await scrollTo(tester, find.text('Supplements & diet'));
    await tapText(tester, 'Supplements & diet');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.textContaining('Creatine'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add_change')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Diet change');
    // The chip in the sheet (an earlier run may have left a Tsom row behind it).
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tsom (fasting)'));
    await tester.pumpAndSettle();
    await snap(tester, '75-add-change');
    await tapText(tester, 'Save');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '76-lifestyle');
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Private photos: two uploads (encrypted on the server), then compare.
    await scrollTo(tester, find.text('Body photos'));
    await tapText(tester, 'Body photos');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    for (final day in ['Yesterday', 'Today']) {
      await tester.tap(find.byKey(const Key('add_photo')));
      await tester.pumpAndSettle();
      await tapText(tester, day);
      await tapText(tester, 'Choose from library');
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }
    await snap(tester, '77-photos');

    await tapText(tester, 'Compare');
    final tiles = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('photo_'),
    );
    await tester.tap(tiles.at(0));
    await tester.tap(tiles.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compare_go')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byKey(const Key('compare_summary')), findsOneWidget);
    await snap(tester, '78-compare');
    await tapText(tester, 'Slider');
    await tester.drag(
      find.byKey(const Key('compare_slider')),
      const Offset(-80, 0),
    );
    await tester.pumpAndSettle();
    await snap(tester, '79-slider');
  });
}

String _mealNow() => switch (DateTime.now().hour) {
  < 11 => 'breakfast',
  < 16 => 'lunch',
  < 21 => 'dinner',
  _ => 'snack',
};
