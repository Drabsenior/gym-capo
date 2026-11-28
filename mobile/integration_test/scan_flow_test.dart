// End-to-end: the camera features against the real API, as the demo user.
// Needs `sail up -d` and `sail artisan db:seed`. With VISION_MODEL=fake the
// answers are canned (and the app says so); with a GEMINI_API_KEY they're
// real. Pass the eval photos folder to scan real pictures:
//   flutter test integration_test/scan_flow_test.dart -d "iPhone 16e" \
//     --dart-define=EVAL_PHOTOS=$PWD/../evals/vision/photos
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:gym_capo/features/body/data/body_repository.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

/// Hands over labelled eval photos in order (the simulator shares the Mac's
/// disk), or painted stand-ins when no folder was given.
class EvalPhotoSource implements PhotoSource {
  EvalPhotoSource(this.files);

  static const folder = String.fromEnvironment('EVAL_PHOTOS');
  final List<String> files;
  final _painted = PaintedPhotoSource();
  var _next = 0;

  @override
  Future<String?> pick({required bool camera}) async {
    if (folder.isEmpty) return _painted.pick(camera: camera);
    return '$folder/${files[_next++ % files.length]}';
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scan a machine, then snap a plate and log it', (tester) async {
    await const FlutterSecureStorage().deleteAll();
    runApp(
      await buildApp(
        notifier: NoPromptNotifier(),
        photoSource: EvalPhotoSource([
          'lat-pulldown-2.jpg',
          'injera-eight-stews.jpg',
        ]),
      ),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000000');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await dismissCelebrations(tester);

    // The machine.
    await tapText(tester, 'Train');
    await tester.tap(find.byKey(const Key('scan_machine')));
    await tester.pumpAndSettle();
    await snap(tester, '80-scan-choose');
    await tester.tap(find.byKey(const Key('scan_camera')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('equipment_name')).evaluate().isNotEmpty ||
          find.byKey(const Key('not_sure')).evaluate().isNotEmpty,
    );
    await snap(tester, '81-machine');
    await scrollTo(tester, find.text('Exercises on it'));
    await snap(tester, '82-machine-exercises');
    await tester.pageBack();
    await tester.pumpAndSettle();

    // The plate.
    await tapText(tester, 'Home');
    await tester.ensureVisible(find.byKey(const Key('home_food_card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_food_card')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    int eaten() => int.parse(
      tester
          .widget<Text>(find.byKey(const Key('kcal_eaten')))
          .data!
          .replaceAll(',', ''),
    );
    final before = eaten();
    await tester.tap(find.byKey(const Key('add_food')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await snap(tester, '83-add-food-snap');
    await tester.tap(find.byKey(const Key('snap_plate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scan_library')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('log_scanned_meal')).evaluate().isNotEmpty ||
          find.byKey(const Key('no_food')).evaluate().isNotEmpty,
    );
    expect(find.byKey(const Key('log_scanned_meal')), findsOneWidget);
    await snap(tester, '84-plate');

    await tester.tap(find.byKey(const Key('log_scanned_meal')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Food log'), findsOneWidget);
    expect(eaten(), greaterThan(before));
    await snap(tester, '85-plate-logged');
  });
}
