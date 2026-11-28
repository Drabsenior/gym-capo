import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/notifications/notifier.dart';
import 'package:gym_capo/features/body/data/body_repository.dart';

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

/// Pumps until [done] is true. For screens that never "settle", like the
/// coach's typing dots.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('Condition not met in $timeout');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

/// True once the coach has finished replying (Send works again).
bool coachIdle(WidgetTester tester) {
  final send = find.byKey(const Key('coach_send'));
  return send.evaluate().isNotEmpty &&
      tester.widget<IconButton>(send).onPressed != null;
}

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
