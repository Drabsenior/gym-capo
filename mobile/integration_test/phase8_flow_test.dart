// End-to-end: a member (the app) and a trainer (this test, through the API)
// chat live over Reverb. Needs `sail up -d` (with the reverb service),
// `sail artisan db:seed`, and BROADCAST_CONNECTION=reverb:
//   flutter test integration_test/phase8_flow_test.dart -d "iPhone 16e"
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/bootstrap.dart';
import 'package:gym_capo/core/config/env.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

/// The trainer's side, straight against the API.
Future<Dio> signIn(String phone) async {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      headers: {'Accept': 'application/json'},
    ),
  );
  final r = await dio.post<Map<String, dynamic>>(
    '/auth/login',
    data: {'phone': phone, 'pin': '258036', 'device_name': 'e2e'},
  );
  dio.options.headers['Authorization'] = 'Bearer ${r.data!['token']}';
  return dio;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'member and trainer chat live; the trainer sees only what is shared',
    (tester) async {
      final trainer = await signIn('+251911000001');
      final member = await signIn('+251911000000');
      // A previous run may have left the demo member connected.
      await member.delete<void>(
        '/trainer',
        options: Options(validateStatus: (_) => true),
      );

      await const FlutterSecureStorage().deleteAll();
      runApp(await buildApp(notifier: NoPromptNotifier()));
      await tester.pumpAndSettle();
      await tapText(tester, 'I already have an account');
      await typeOnPad(tester, '911000000');
      await tapText(tester, 'Continue');
      await typeOnPad(tester, '258036');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await dismissCelebrations(tester);

      // Connect with the demo trainer's code, sharing workouts only.
      await tapText(tester, 'Coach');
      await pumpUntil(
        tester,
        () =>
            find.byKey(const Key('trainer_connect_card')).evaluate().isNotEmpty,
      );
      await tester.tap(find.byKey(const Key('trainer_connect_card')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('trainer_code')), 'gym2et');
      await pumpUntil(
        tester,
        () => find.text('Connect with Coach Selam?').evaluate().isNotEmpty,
      );
      await snap(tester, 'p8_connect');
      await tester.tap(find.byKey(const Key('share_workouts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('trainer_connect')));
      await pumpUntil(
        tester,
        () => find.byKey(const Key('trainer_say_hi')).evaluate().isNotEmpty,
      );
      await tester.tap(find.byKey(const Key('trainer_say_hi')));
      await pumpUntil(tester, () => find.text('Live').evaluate().isNotEmpty);

      // Member → trainer.
      await tester.tap(find.text('💪 Done today’s workout'));
      await tester.pumpAndSettle();

      final clients = await trainer.get<Map<String, dynamic>>('/clients');
      final link = (clients.data!['clients'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((c) => (c['client'] as Map)['name'] == 'Demo Lifter');
      final linkId = link['id'] as int;
      expect(link['sharing'], {
        'workouts': true,
        'weight': false,
        'food': false,
      });
      expect((link['last_message'] as Map)['body'], '💪 Done today’s workout');

      // Trainer → member, over the socket (the chat says Live, so it isn't
      // polling).
      final sent = Stopwatch()..start();
      await trainer.post<void>(
        '/coaching/$linkId/messages',
        data: {'body': 'Konjo! Squats on Friday? 🔥'},
      );
      await pumpUntil(
        tester,
        () => find.text('Konjo! Squats on Friday? 🔥').evaluate().isNotEmpty,
        timeout: const Duration(seconds: 5),
      );
      // ignore: avoid_print
      print(
        'LIVE: trainer message on screen after ${sent.elapsedMilliseconds} ms',
      );
      await snap(tester, 'p8_chat');

      // The app marked it read.
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      final msgs = await trainer.get<Map<String, dynamic>>(
        '/coaching/$linkId/messages',
      );
      final last = (msgs.data!['messages'] as List)
          .cast<Map<String, dynamic>>()
          .last;
      expect(last['read_at'], isNotNull);

      // The trainer sees training numbers, never weight or food.
      final progress = await trainer.get<Map<String, dynamic>>(
        '/clients/$linkId/progress',
      );
      expect(progress.data!.containsKey('training'), isTrue);
      expect(progress.data!.containsKey('weight'), isFalse);
      expect(progress.data!.containsKey('food'), isFalse);

      // End it from the app; the trainer loses access at once.
      await tester.tap(find.byKey(const Key('trainer_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('end_coaching')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('end_coaching_confirm')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byKey(const Key('trainer_connect_card')), findsOneWidget);

      final after = await trainer.get<Map<String, dynamic>>(
        '/clients/$linkId/progress',
        options: Options(validateStatus: (_) => true),
      );
      expect(after.statusCode, 404);
    },
  );

  testWidgets('the trainer\'s side: clients, live messages, shared numbers', (
    tester,
  ) async {
    final member = await signIn('+251911000000');
    await member.delete<void>(
      '/trainer',
      options: Options(validateStatus: (_) => true),
    );
    final link = await member.post<Map<String, dynamic>>(
      '/trainer',
      data: {
        'code': 'CAPO-GYM2ET',
        'sharing': {'workouts': true, 'weight': true, 'food': false},
      },
    );
    final linkId = (link.data!['coaching'] as Map)['id'] as int;

    await const FlutterSecureStorage().deleteAll();
    runApp(await buildApp(notifier: NoPromptNotifier()));
    await tester.pumpAndSettle();
    await tapText(tester, 'I already have an account');
    await typeOnPad(tester, '911000001');
    await tapText(tester, 'Continue');
    await typeOnPad(tester, '258036');
    await pumpUntil(
      tester,
      () => find.byKey(Key('client_$linkId')).evaluate().isNotEmpty,
    );

    // A message from the client bumps them, live.
    await member.post<void>(
      '/coaching/$linkId/messages',
      data: {'body': 'Coach, my knees hate lunges 😅'},
    );
    await pumpUntil(
      tester,
      () => find.byKey(Key('client_unread_$linkId')).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 5),
    );
    await snap(tester, 'p8_trainer_home');

    await tester.tap(find.byKey(Key('client_$linkId')));
    await pumpUntil(
      tester,
      () => find.text('Coach, my knees hate lunges 😅').evaluate().isNotEmpty,
    );
    await snap(tester, 'p8_trainer_chat');

    await tester.tap(find.byKey(const Key('tab_progress')));
    await pumpUntil(
      tester,
      () => find.text('🍽️ Food · private').evaluate().isNotEmpty,
    );
    await snap(tester, 'p8_trainer_progress');

    // The client switches weight off: the trainer's screen follows.
    await member.patch<void>('/trainer/sharing', data: {'weight': false});
    await pumpUntil(
      tester,
      () => find.text('⚖️ Weight · private').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 5),
    );

    await member.delete<void>('/trainer');
  });
}
