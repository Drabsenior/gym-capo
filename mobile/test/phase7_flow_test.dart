import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/routines/data/link.dart';
import 'package:gym_capo/features/routines/data/routine.dart';
import 'package:gym_capo/features/workout/ui/widgets/exercise_card.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/phase7_fakes.dart';
import 'helpers/workout_fakes.dart';

void main() {
  Future<void> openImport(
    WidgetTester tester, {
    required FakeRoutineRepository routines,
    FakeWorkoutRepository? workouts,
  }) async {
    await pumpGymCapo(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      routines: routines,
      workouts: workouts,
    );
    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.byKey(const Key('import_workout')));
  }

  group('video import', () {
    testWidgets(
      'a link becomes a checked routine, then a workout with up-next',
      (tester) async {
        final workouts = FakeWorkoutRepository();
        final routines = FakeRoutineRepository(workouts: workouts);
        await openImport(tester, routines: routines, workouts: workouts);

        await tester.enterText(
          find.byKey(const Key('import_url')),
          'https://www.tiktok.com/@coach.selam/video/1',
        );
        await tester.tap(find.byKey(const Key('import_go')));
        await tester.pumpAndSettle();

        expect(
          routines.links.single.$1,
          'https://www.tiktok.com/@coach.selam/video/1',
        );
        expect(find.text('🎵 TikTok · coach.selam'), findsOneWidget);
        expect(
          find.text("🤔 Our guess: the video didn't say how many"),
          findsOneWidget,
        ); // push-ups had no reps given

        // "Sissy squat" has no library match: saving says so.
        await scrollAndTap(tester, find.byKey(const Key('save_routine')));
        expect(
          find.text('Pick a library exercise for "Sissy squat".'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 5)); // the message fades
        await tester.pumpAndSettle();

        // Drop it, add a set of squats, save.
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('line_Sissy squat')),
            matching: find.byTooltip('Remove'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('more_sets_Squats')));
        await tester.pumpAndSettle();
        expect(find.text('4 × 12'), findsOneWidget);
        await tester.tap(find.byKey(const Key('save_routine')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('routine_saved')), findsOneWidget);
        expect(routines.savedDraft!.lines.map((l) => (l.name, l.sets)), [
          ('Squats', 4),
          ('Push ups', 3),
        ]);

        await tester.tap(find.byKey(const Key('start_routine_now')));
        await tester.pumpAndSettle();

        expect(find.text('Up next from Quick leg day'), findsOneWidget);
        expect(find.text('Squat · 4 × 12'), findsOneWidget);
        await tester.tap(find.byKey(Key('up_next_${squat.id}')));
        await tester.pumpAndSettle();
        expect(find.byType(ExerciseCard), findsOneWidget);
        expect(
          find.text('Squat · 4 × 12'),
          findsNothing,
        ); // done ones leave the list
        expect(find.text('Push-Up · 3 × 10'), findsOneWidget);
      },
    );

    testWidgets('a post we can\'t read asks for its caption', (tester) async {
      final routines = FakeRoutineRepository(
        error: const ApiException(
          'Please fix the highlighted fields.',
          statusCode: 422,
          fieldErrors: {
            'caption':
                "We couldn't read that post. Paste its caption and we'll work from that.",
          },
        ),
      );
      await openImport(tester, routines: routines);

      await tester.enterText(
        find.byKey(const Key('import_url')),
        'https://www.instagram.com/p/abc/',
      );
      await tester.tap(find.byKey(const Key('import_go')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining("We couldn't read that post."),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('import_caption')),
        '5x5 squats',
      );
      await tester.tap(find.byKey(const Key('import_go')));
      await tester.pumpAndSettle();

      expect(routines.links.last, (
        'https://www.instagram.com/p/abc/',
        '5x5 squats',
      ));
      expect(find.byKey(const Key('save_routine')), findsOneWidget);
    });

    testWidgets('a saved video works too, and a dance is not a workout', (
      tester,
    ) async {
      final routines = FakeRoutineRepository(
        draft: const ImportDraft(
          isWorkout: false,
          title: 'Imported workout',
          lines: [],
          source: RoutineSource.video,
          model: 'gemini-3.5-flash-lite',
        ),
      );
      await openImport(tester, routines: routines);

      await scrollAndTap(tester, find.byKey(const Key('import_video')));

      expect(routines.videos, ['/tmp/set.mov']);
      expect(find.byKey(const Key('not_a_workout')), findsOneWidget);
    });

    testWidgets('saved routines start from the Train tab', (tester) async {
      final workouts = FakeWorkoutRepository();
      final routines = FakeRoutineRepository(workouts: workouts);
      await routines.save(
        squatDraft.copyWith(lines: squatDraft.lines.take(2).toList()),
      );
      await pumpGymCapo(
        tester,
        auth: FakeAuthRepository(savedUser: onboardedUser),
        routines: routines,
        workouts: workouts,
      );
      await tester.tap(find.text('Train'));
      await tester.pumpAndSettle();

      await scrollAndTap(tester, find.byKey(const Key('start_routine_1')));

      expect(find.text('Up next from Quick leg day'), findsOneWidget);
    });

    test('only video-platform https links count', () {
      expect(isWorkoutLink('https://vm.tiktok.com/ZM123/'), isTrue);
      expect(isWorkoutLink('https://youtu.be/abc'), isTrue);
      expect(isWorkoutLink('http://www.tiktok.com/@x'), isFalse);
      expect(isWorkoutLink('https://tiktok.com.evil.io/x'), isFalse);
      expect(isWorkoutLink('my squats are 5x5'), isFalse);
    });
  });

  group('weekly review', () {
    Future<void> openReview(
      WidgetTester tester,
      FakeReviewRepository review,
    ) async {
      await pumpGymCapo(
        tester,
        auth: FakeAuthRepository(savedUser: onboardedUser),
        review: review,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('home_review_card')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('home_review_card')));
      await tester.pumpAndSettle();
    }

    testWidgets('the summary, then the numbers behind it', (tester) async {
      await openReview(tester, FakeReviewRepository());

      expect(find.text('23 Nov – 29 Nov'), findsOneWidget);
      expect(
        find.textContaining('new Bench Press best of 76 kg'),
        findsOneWidget,
      );
      expect(
        find.text('✍️ Written by AI · every number checked against your data'),
        findsOneWidget,
      );
      expect(find.text('2 of 3'), findsOneWidget);
      expect(
        find.text('🏆 Bench Press: estimated max 76 kg (was 70 kg)'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('review_correlation_note')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weight down 1.8 kg'), findsOneWidget);
      expect(find.byKey(const Key('review_safe_minimum')), findsNothing);
    });

    testWidgets('eating below the safe minimum is called out', (tester) async {
      await openReview(
        tester,
        FakeReviewRepository(
          review: weekReview(belowMinimum: true, byAi: false),
        ),
      );

      expect(find.text('📝 Your numbers, in plain words'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('review_safe_minimum')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('below the safe minimum'), findsOneWidget);
    });
  });

  group('form check', () {
    testWidgets('it explains where the video goes before anything is sent', (
      tester,
    ) async {
      final formCheck = FakeFormCheckRepository();
      final videos = FakeVideoSource();
      await pumpGymCapo(
        tester,
        auth: FakeAuthRepository(savedUser: onboardedUser),
        formCheck: formCheck,
        videos: videos,
      );
      await tester.tap(find.text('Train'));
      await tester.pumpAndSettle();
      await scrollAndTap(tester, find.text('Browse exercises'));
      await tester.tap(find.text('Bench Press'));
      await tester.pumpAndSettle();
      await scrollAndTap(tester, find.byKey(const Key('form_check')));

      expect(find.byKey(const Key('form_consent')), findsOneWidget);
      expect(formCheck.sent, isEmpty);

      await tester.tap(find.byKey(const Key('form_library')));
      await tester.pumpAndSettle();

      expect(videos.asked, [false]);
      expect(formCheck.sent.single, ('/tmp/set.mov', bench.id, true));
      expect(find.text('Solid depth with steady control.'), findsOneWidget);
      expect(find.text('Chest up'), findsOneWidget);
      expect(find.text('5 reps spotted'), findsOneWidget);
    });
  });
}
