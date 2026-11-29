// A slow walk through the app for the README's screenshots and recording.
// Run on clean demo data, with the screen being recorded:
//   (cd backend && ./vendor/bin/sail artisan demo:reset)
//   ./scripts/record-demo.sh
// It asks the real coach a question, so with Gemini configured it makes a
// few free-tier calls. It ends coaching again, so it can be run repeatedly.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:gym_capo/core/config/env.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

/// Lets a screen sit long enough to be seen in the recording.
Future<void> linger(WidgetTester tester, [int ms = 1600]) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> signInAs(WidgetTester tester, String digits) async {
  await tapText(tester, 'I already have an account');
  await typeOnPad(tester, digits);
  await tapText(tester, 'Continue');
  await typeOnPad(tester, '258036');
  await tester.pumpAndSettle(const Duration(seconds: 1));
  await dismissCelebrations(tester);
}

Future<void> slowScroll(WidgetTester tester, double by) async {
  await tester.drag(find.byType(Scrollable).first, Offset(0, -by));
  await tester.pumpAndSettle();
  await linger(tester, 1200);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo tour', (tester) async {
    final api = Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl,
        headers: {'Accept': 'application/json'},
      ),
    );
    Future<Dio> as(String phone) async {
      final r = await api.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'phone': phone, 'pin': '258036', 'device_name': 'demo'},
      );
      return Dio(
        BaseOptions(
          baseUrl: Env.apiBaseUrl,
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer ${r.data!['token']}',
          },
        ),
      );
    }

    final member = await as('+251911000000');
    final trainer = await as('+251911000001');
    await member.delete<void>(
      '/trainer',
      options: Options(validateStatus: (_) => true),
    );

    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();
    await linger(tester, 1200);
    await signInAs(tester, '911000000');

    // Home.
    await snap(tester, 'home');
    await slowScroll(tester, 500);
    await slowScroll(tester, -500);

    // Train.
    await tapText(tester, 'Train');
    await linger(tester);
    await snap(tester, 'train');

    // The coach answers from real data.
    await tapText(tester, 'Coach');
    await pumpUntil(tester, () => coachIdle(tester));
    await tester.tap(find.byTooltip('New chat'));
    await pumpUntil(
      tester,
      () => find.text('Ask me about your training').evaluate().isNotEmpty,
    );
    await tester.tap(find.text("How's my bench progressing? 🏋️").first);
    await tester.pump(const Duration(milliseconds: 500));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('coach_bubble')).evaluate().isNotEmpty &&
          coachIdle(tester),
      timeout: const Duration(seconds: 60),
    );
    await linger(tester, 2500);
    await snap(tester, 'coach');

    // Progress.
    await tapText(tester, 'Progress');
    await linger(tester);
    await snap(tester, 'progress');
    await slowScroll(tester, 600);

    // The weekly review (written by the AI, checked by code).
    await tapText(tester, 'Home');
    await tester.scrollUntilVisible(
      find.byKey(const Key('home_review_card')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('home_review_card')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('review_summary')).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
    );
    await linger(tester, 2500);
    await snap(tester, 'review');
    await slowScroll(tester, 600);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A human trainer: connect with a code, then chat live.
    await tapText(tester, 'Coach');
    await tester.tap(find.byKey(const Key('trainer_connect_card')));
    await tester.pumpAndSettle();
    for (final ch in 'GYM2ET'.split('')) {
      final now = tester
          .widget<TextField>(find.byKey(const Key('trainer_code')))
          .controller!
          .text;
      await tester.enterText(find.byKey(const Key('trainer_code')), now + ch);
      await linger(tester, 180);
    }
    await pumpUntil(
      tester,
      () => find.text('Connect with Coach Selam?').evaluate().isNotEmpty,
    );
    await linger(tester, 900);
    await tester.tap(find.byKey(const Key('share_workouts')));
    await linger(tester, 600);
    await tester.tap(find.byKey(const Key('share_weight')));
    await linger(tester, 900);
    await snap(tester, 'trainer_connect');
    await tester.tap(find.byKey(const Key('trainer_connect')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('trainer_say_hi')).evaluate().isNotEmpty,
    );
    await linger(tester, 1200);
    await tester.tap(find.byKey(const Key('trainer_say_hi')));
    await pumpUntil(tester, () => find.text('Live').evaluate().isNotEmpty);
    await tester.tap(find.text('💪 Done today’s workout'));
    await linger(tester, 1200);

    final clients = await trainer.get<Map<String, dynamic>>('/clients');
    final linkId = (clients.data!['clients'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((c) => (c['client'] as Map)['name'] == 'Demo Lifter')['id'];
    await trainer.post<void>(
      '/coaching/$linkId/messages',
      data: {
        'body': 'Konjo! 🔥 Squats on Friday, and add 2.5 kg to the bench.',
      },
    );
    await pumpUntil(
      tester,
      () => find.textContaining('Konjo!').evaluate().isNotEmpty,
    );
    await linger(tester, 2500);
    await snap(tester, 'trainer_chat');

    // The trainer's side of the same chat.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText(tester, 'Home');
    // Home is still scrolled down from the review card.
    await tester.scrollUntilVisible(
      find.byTooltip('Sign out'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    await signInAs(tester, '911000001');
    await linger(tester, 1500);
    await snap(tester, 'trainer_home');
    await tester.tap(find.byKey(Key('client_$linkId')));
    await tester.pumpAndSettle();
    await linger(tester, 1500);
    await tester.tap(find.byKey(const Key('tab_progress')));
    await pumpUntil(
      tester,
      () => find.text('🍽️ Food · private').evaluate().isNotEmpty,
    );
    await linger(tester, 2500);
    await snap(tester, 'trainer_progress');

    // Leave the demo as it was.
    await member.delete<void>('/trainer');
  });
}
