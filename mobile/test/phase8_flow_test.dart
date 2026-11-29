import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/realtime/live.dart';
import 'package:gym_capo/core/routing/app_router.dart';
import 'package:gym_capo/features/auth/logic/auth_state.dart';
import 'package:gym_capo/features/trainer/data/trainer.dart';
import 'package:gym_capo/features/trainer/logic/connect_cubit.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/trainer_fakes.dart';

void main() {
  group('who goes where', () {
    test('trainers live under /clients; members never get there', () {
      const trainer = AuthAuthenticated(trainerUser);
      expect(authRedirect(trainer, Routes.home), Routes.clients);
      expect(authRedirect(trainer, Routes.onboarding), Routes.clients);
      expect(authRedirect(trainer, Routes.client(3)), isNull);

      final member = AuthAuthenticated(onboardedUser);
      expect(authRedirect(member, Routes.clients), Routes.home);
      expect(authRedirect(member, Routes.trainerConnect), isNull);
    });

    test('a code is cleaned up however it is typed or pasted', () {
      final cubit = ConnectCubit(FakeTrainerRepository());
      cubit.setCode('capo-gy');
      expect(cubit.state.code, 'GY');
      cubit.setCode('CAPO 7k2-q9m and more');
      expect(cubit.state.code, '7K2Q9M');
      cubit.setCode('O0I1L');
      expect(cubit.state.code, ''); // look-alikes aren't in codes
    });
  });

  group('member', () {
    Future<void> openCoachTab(
      WidgetTester tester, {
      required FakeTrainerRepository trainer,
      FakeLive? live,
    }) async {
      await pumpGymCapo(
        tester,
        auth: FakeAuthRepository(savedUser: onboardedUser),
        trainer: trainer,
        live: live,
      );
      await tester.tap(find.text('Coach'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'connects with a code, shares only what they pick, then chats live',
      (tester) async {
        final trainer = FakeTrainerRepository();
        final live = FakeLive();
        await openCoachTab(tester, trainer: trainer, live: live);

        await tester.tap(find.byKey(const Key('trainer_connect_card')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('trainer_code')), 'gym2et');
        await tester.pumpAndSettle();

        expect(trainer.lookups, ['CAPO-GYM2ET']);
        expect(find.text('Connect with Coach Selam?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('share_weight')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('trainer_connect')));
        await tester.pumpAndSettle();

        expect(trainer.connectedWith, const Sharing(weight: true));
        expect(find.text("You're in Coach Selam's crew"), findsOneWidget);

        await tester.tap(find.byKey(const Key('trainer_say_hi')));
        await tester.pumpAndSettle();
        expect(find.text('Say selam to Coach Selam.'), findsOneWidget);
        expect(find.text('Live'), findsOneWidget);
        expect(live.listening('coaching.7'), isTrue);

        // One tap, no typing.
        await tester.tap(find.text('💪 Done today’s workout'));
        await tester.pumpAndSettle();
        expect(trainer.chats[7]!.single.body, '💪 Done today’s workout');
        expect(find.byKey(const Key('bubble_1000')), findsOneWidget);

        // The trainer types, then answers.
        live.push('coaching.7', 'client-typing', {'user_id': 50});
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Coach Selam is typing…'), findsOneWidget);
        live.push('coaching.7', 'message.sent', {
          'link_id': 7,
          'message': messageJson(2001, 'Love it. Squats Friday?', senderId: 50),
        });
        await tester.pumpAndSettle();
        expect(find.text('Love it. Squats Friday?'), findsOneWidget);
        expect(find.text('Coach Selam is typing…'), findsNothing);
        expect(trainer.reads.last, (7, 2001)); // read while on screen

        // They read mine.
        live.push('coaching.7', 'messages.read', {
          'reader_id': 50,
          'up_to_id': 1000,
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Seen'), findsOneWidget);

        // Typing tells the other side, at most every few seconds.
        await tester.enterText(find.byKey(const Key('chat_input')), 'Y');
        await tester.enterText(find.byKey(const Key('chat_input')), 'Ye');
        expect(live.whispers.map((w) => w.$2), ['client-typing']);
      },
    );

    testWidgets('a wrong code says so and saves nothing', (tester) async {
      final trainer = FakeTrainerRepository();
      await openCoachTab(tester, trainer: trainer);
      await tester.tap(find.byKey(const Key('trainer_connect_card')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('trainer_code')), 'ABCDEF');
      await tester.pumpAndSettle();

      expect(find.text('No trainer has that code.'), findsOneWidget);
      expect(trainer.connectedWith, isNull);
    });

    testWidgets('changes what is shared, and can end it', (tester) async {
      final trainer = FakeTrainerRepository(
        coaching: const Coaching(
          id: 7,
          trainerName: 'Coach Selam',
          sharing: Sharing(workouts: true),
          unread: 2,
        ),
      );
      await openCoachTab(tester, trainer: trainer);

      expect(find.text('2 new'), findsOneWidget);
      await tester.tap(find.byKey(const Key('trainer_card')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('trainer_sharing')));
      await tester.pumpAndSettle();
      expect(find.text('What Coach Selam can see'), findsOneWidget);
      await tester.tap(find.byKey(const Key('share_food')));
      await tester.pumpAndSettle();
      expect(
        trainer.sharingUpdates.single,
        const Sharing(workouts: true, food: true),
      );
      await tester.tapAt(const Offset(20, 40)); // close the sheet
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('trainer_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('end_coaching')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('end_coaching_confirm')));
      await tester.pumpAndSettle();

      expect(trainer.ended, 1);
      expect(find.byKey(const Key('trainer_connect_card')), findsOneWidget);
      expect(find.text('2 new'), findsNothing);
    });

    testWidgets('with the socket down, the chat refreshes on its own', (
      tester,
    ) async {
      final trainer = FakeTrainerRepository(
        coaching: const Coaching(
          id: 7,
          trainerName: 'Coach Selam',
          sharing: Sharing(),
          unread: 0,
        ),
      );
      final live = FakeLive()..current = LiveStatus.offline;
      await openCoachTab(tester, trainer: trainer, live: live);
      await tester.tap(find.byKey(const Key('trainer_card')));
      await tester.pumpAndSettle();
      expect(find.text('Auto-refreshing'), findsOneWidget);

      trainer.chats[7] = [
        ChatMessage.fromJson(messageJson(3001, 'Still there?', senderId: 50)),
      ];
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Still there?'), findsOneWidget);

      // Back online: polling stops.
      live.setStatus(LiveStatus.live);
      await tester.pumpAndSettle();
      final loads = trainer.messageLoads;
      await tester.pump(const Duration(seconds: 20));
      expect(trainer.messageLoads, loads);
      expect(find.text('Live'), findsOneWidget);
    });

    testWidgets('when coaching ends, the chat turns read-only', (tester) async {
      final trainer = FakeTrainerRepository(
        coaching: const Coaching(
          id: 7,
          trainerName: 'Coach Selam',
          sharing: Sharing(),
          unread: 0,
        ),
      );
      final live = FakeLive();
      await openCoachTab(tester, trainer: trainer, live: live);
      await tester.tap(find.byKey(const Key('trainer_card')));
      await tester.pumpAndSettle();

      live.push('coaching.7', 'coaching.updated', {
        'link_id': 7,
        'reason': 'ended',
        'ended': true,
      });
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chat_ended')), findsOneWidget);
      expect(find.byKey(const Key('chat_input')), findsNothing);
    });
  });

  group('trainer', () {
    final abel = ClientCard(
      linkId: 7,
      name: 'Abel Tesfaye',
      sharing: const Sharing(workouts: true, food: true),
      unread: 0,
      connectedAt: DateTime(2026, 11, 20),
      last: LastMessage(
        'Thanks coach',
        fromMe: false,
        sentAt: DateTime(2026, 11, 28, 18),
      ),
    );
    final hana = ClientCard(
      linkId: 8,
      name: 'Hana Girma',
      sharing: const Sharing(),
      unread: 0,
      connectedAt: DateTime(2026, 11, 22),
    );

    Future<void> openHome(
      WidgetTester tester,
      FakeTrainerRepository trainer,
      FakeLive live,
    ) => pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: trainerUser),
      trainer: trainer,
      live: live,
    );

    testWidgets(
      'sees their code and clients; a new message moves a client up',
      (tester) async {
        final trainer = FakeTrainerRepository(meId: 50, clients: [abel, hana]);
        final live = FakeLive();
        await openHome(tester, trainer, live);

        expect(find.text('Your clients'), findsOneWidget);
        expect(find.text('CAPO-GYM2ET'), findsOneWidget);
        expect(find.text('Coach'), findsNothing); // no member tabs

        live.push('users.50', 'message.sent', {
          'link_id': 8,
          'message': messageJson(4001, 'Can we move Friday?', senderId: 2),
        });
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('client_unread_8')), findsOneWidget);
        final hanaY = tester.getTopLeft(find.byKey(const Key('client_8'))).dy;
        final abelY = tester.getTopLeft(find.byKey(const Key('client_7'))).dy;
        expect(hanaY, lessThan(abelY));
      },
    );

    testWidgets('opens a client: chat, and only the numbers they share', (
      tester,
    ) async {
      final trainer = FakeTrainerRepository(
        meId: 50,
        clients: [abel],
        chats: {
          7: [
            ChatMessage.fromJson(messageJson(10, 'Thanks coach', senderId: 1)),
          ],
        },
      );
      final live = FakeLive();
      await openHome(tester, trainer, live);

      await tester.tap(find.byKey(const Key('client_7')));
      await tester.pumpAndSettle();
      expect(find.text('Thanks coach'), findsOneWidget);
      expect(trainer.reads.single, (7, 10));

      await tester.tap(find.text('🔥 Great work this week'));
      await tester.pumpAndSettle();
      expect(trainer.chats[7]!.last.senderId, 50);

      await tester.tap(find.byKey(const Key('tab_progress')));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      expect(find.text('Bench Press · 3 sets · top 80 kg × 5'), findsOneWidget);
      expect(find.text('⚖️ Weight · private'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('below their safe minimum'),
        300,
        scrollable: find.byType(Scrollable).last,
      );

      // The client switches food off: it's gone at once.
      trainer.progressData = progressJson(
        sharing: const Sharing(workouts: true),
      );
      live.push('coaching.7', 'coaching.updated', {
        'link_id': 7,
        'reason': 'sharing',
        'sharing': {'workouts': true, 'weight': false, 'food': false},
        'ended': false,
      });
      await tester.pumpAndSettle();
      expect(trainer.progressLoads, 2);
      expect(find.textContaining('below their safe minimum'), findsNothing);
      expect(find.text('🍽️ Food · private'), findsOneWidget);
    });

    testWidgets('a client sharing nothing gets a nudge, not numbers', (
      tester,
    ) async {
      final trainer = FakeTrainerRepository(
        meId: 50,
        clients: [hana],
        progress: progressJson(sharing: const Sharing()),
      );
      await openHome(tester, trainer, FakeLive());

      await tester.tap(find.byKey(const Key('client_8')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab_progress')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('progress_nothing_shared')), findsOneWidget);
    });
  });
}
