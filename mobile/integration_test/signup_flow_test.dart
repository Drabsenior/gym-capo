// End-to-end: drives the real app against the real API.
//
// Needs the backend running (`sail up -d`), then:
//   flutter test integration_test -d "iPhone 16e"
//
// Each `snap` prints a marker and pauses, so a script watching the log can
// take a simulator screenshot of that screen.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/widgets/ruler_picker.dart';
import 'package:gym_capo/main.dart' as app;
import 'package:integration_test/integration_test.dart';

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
  await tester.tap(find.text(text));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

/// Choice cards move on by themselves after a short pause.
Future<void> tapCard(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign up and onboard against the real API', (tester) async {
    // A fresh Ethiopian mobile number each run: 9 + 8 random digits.
    final phone = '9${Random().nextInt(90000000) + 10000000}';

    // Start signed out: a previous run leaves its session in the Keychain.
    await const FlutterSecureStorage().deleteAll();

    app.main();
    await snap(tester, '01-welcome');

    await tapText(tester, "Let's get started");
    await tester.enterText(
      find.byKey(const Key('signup_name')),
      'Abel Tesfaye',
    );
    await snap(tester, '02-name');
    await tapText(tester, 'Continue');

    await typeOnPad(tester, phone);
    await snap(tester, '03-phone');
    await tapText(tester, 'Continue');

    await typeOnPad(tester, '2580');
    await snap(tester, '04-pin');
    await typeOnPad(tester, '36');
    await typeOnPad(tester, '258036');

    // Real API round trip: register, then the router sends us to onboarding.
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text("Hey Abel! Let's get to know you"), findsOneWidget);
    await snap(tester, '05-sex');
    await tapCard(tester, 'Male');

    await snap(tester, '06-birthday');
    await tapText(tester, 'Continue');

    final ruler = find.descendant(
      of: find.byType(RulerPicker),
      matching: find.byType(ListView),
    );
    await tester.fling(ruler, const Offset(-160, 0), 600);
    await snap(tester, '07-height');
    await tapText(tester, 'Continue');

    await tester.fling(ruler, const Offset(-200, 0), 600);
    await snap(tester, '08-weight');
    await tapText(tester, 'Continue');

    await snap(tester, '09-goal');
    await tapCard(tester, 'Lose fat');

    await snap(tester, '10-target');
    await tapText(tester, 'Set target');

    await snap(tester, '11-experience');
    await tapCard(tester, 'Intermediate');

    await tester.tap(find.byKey(const Key('day_2')));
    await tester.pump();
    await snap(tester, '12-days');
    await tapText(tester, "Let's go 💪");

    // Real API round trip: PUT /me/profile, then home.
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Hey Abel 👋'), findsOneWidget);
    await snap(tester, '13-home');

    // ignore: avoid_print
    print('PHONE:+251$phone');
  });
}
