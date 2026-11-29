import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/notifications/notifier.dart';
import 'features/account/data/account_repository.dart';
import 'core/realtime/live.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/time/clock.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/logic/auth_cubit.dart';
import 'features/auth/logic/auth_state.dart';
import 'features/body/data/body_repository.dart';
import 'features/coach/data/coach_repository.dart';
import 'features/food/data/food_repository.dart';
import 'features/coach/logic/coach_cubit.dart';
import 'features/exercises/data/exercise_repository.dart';
import 'features/health_check/data/health_repository.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/progress/data/milestone_feed.dart';
import 'features/progress/data/phone_health.dart';
import 'features/progress/data/progress_repository.dart';
import 'features/progress/ui/celebration_host.dart';
import 'features/form_check/data/form_check.dart';
import 'features/review/data/review_repository.dart';
import 'features/routines/data/routine_repository.dart';
import 'features/scan/data/scan_repository.dart';
import 'features/trainer/data/trainer_repository.dart';
import 'features/workout/data/workout_repository.dart';
import 'features/workout/logic/active_workout_cubit.dart';
import 'features/workout/logic/rest_timer_cubit.dart';

class GymCapoApp extends StatefulWidget {
  const GymCapoApp({
    super.key,
    required this.authRepository,
    required this.profileRepository,
    required this.healthRepository,
    required this.exerciseRepository,
    required this.workoutRepository,
    required this.progressRepository,
    required this.coachRepository,
    required this.foodRepository,
    required this.bodyRepository,
    required this.scanRepository,
    required this.routineRepository,
    required this.reviewRepository,
    required this.formCheckRepository,
    required this.trainerRepository,
    required this.accountRepository,
    this.fileSharer = const SystemFileSharer(),
    required this.live,
    required this.milestoneFeed,
    required this.notifier,
    this.phoneHealth = const NoPhoneHealth(),
    this.photoSource,
    this.videoSource,
    this.clock = const SystemClock(),
  });

  // Passed in rather than built here, so tests can hand in fakes.
  final AuthRepository authRepository;
  final ProfileRepository profileRepository;
  final HealthRepository healthRepository;
  final ExerciseRepository exerciseRepository;
  final WorkoutRepository workoutRepository;
  final ProgressRepository progressRepository;
  final CoachRepository coachRepository;
  final FoodRepository foodRepository;
  final BodyRepository bodyRepository;
  final ScanRepository scanRepository;
  final RoutineRepository routineRepository;
  final ReviewRepository reviewRepository;
  final FormCheckRepository formCheckRepository;
  final TrainerRepository trainerRepository;
  final AccountRepository accountRepository;

  /// The share sheet for the export; a fake in tests.
  final FileSharer fileSharer;

  /// Live updates (trainer chat); a fake in widget tests.
  final Live live;

  /// Camera and photo library; the real one unless a test hands in a fake.
  final PhotoSource? photoSource;

  /// Camera and library for videos; the real one unless a test hands in a fake.
  final VideoSource? videoSource;
  final MilestoneFeed milestoneFeed;
  final PhoneHealth phoneHealth;
  final Notifier notifier;
  final Clock clock;

  @override
  State<GymCapoApp> createState() => _GymCapoAppState();
}

class _GymCapoAppState extends State<GymCapoApp> {
  // Created once for the app's lifetime. Building them in build() would make
  // a new router (and lose navigation) on every rebuild.
  late final AuthCubit _auth = AuthCubit(widget.authRepository)..restore();
  late final ActiveWorkoutCubit _workout = ActiveWorkoutCubit(
    widget.workoutRepository,
    widget.exerciseRepository,
    widget.notifier,
  );
  late final RestTimerCubit _rest = RestTimerCubit(
    widget.clock,
    widget.notifier,
  );
  late final CoachCubit _coach = CoachCubit(widget.coachRepository);
  late final GoRouter _router = createRouter(_auth);

  @override
  void dispose() {
    _router.dispose();
    _rest.close();
    _coach.close();
    _workout.close();
    _auth.close();
    super.dispose();
  }

  /// Loads the workout in progress once someone is signed in with a
  /// profile, and forgets it when they sign out.
  void _onAuthChanged(BuildContext context, AuthState state) {
    switch (state) {
      case AuthAuthenticated(:final user) when user.hasProfile:
        _workout.load();
        widget.notifier.scheduleDailyPlanReminder();
        widget.notifier.scheduleWeeklyReviewReminder();
      case AuthUnauthenticated():
        _rest.skip();
        _workout.reset();
        _coach.reset();
        widget.bodyRepository.clearCache();
        widget.notifier.cancelDailyPlanReminder();
        widget.notifier.cancelWeeklyReviewReminder();
        widget.live.close();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.authRepository),
        RepositoryProvider.value(value: widget.profileRepository),
        RepositoryProvider.value(value: widget.healthRepository),
        RepositoryProvider.value(value: widget.exerciseRepository),
        RepositoryProvider.value(value: widget.workoutRepository),
        RepositoryProvider.value(value: widget.progressRepository),
        RepositoryProvider.value(value: widget.coachRepository),
        RepositoryProvider.value(value: widget.foodRepository),
        RepositoryProvider.value(value: widget.bodyRepository),
        RepositoryProvider.value(value: widget.scanRepository),
        RepositoryProvider.value(value: widget.routineRepository),
        RepositoryProvider.value(value: widget.reviewRepository),
        RepositoryProvider.value(value: widget.formCheckRepository),
        RepositoryProvider.value(value: widget.trainerRepository),
        RepositoryProvider.value(value: widget.accountRepository),
        RepositoryProvider<FileSharer>.value(value: widget.fileSharer),
        RepositoryProvider<Live>.value(value: widget.live),
        RepositoryProvider<VideoSource>.value(
          value: widget.videoSource ?? DeviceVideoSource(),
        ),
        RepositoryProvider<PhotoSource>.value(
          value: widget.photoSource ?? DevicePhotoSource(),
        ),
        RepositoryProvider.value(value: widget.milestoneFeed),
        RepositoryProvider<PhoneHealth>.value(value: widget.phoneHealth),
        RepositoryProvider<Notifier>.value(value: widget.notifier),
        RepositoryProvider<Clock>.value(value: widget.clock),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _auth),
          BlocProvider.value(value: _workout),
          BlocProvider.value(value: _rest),
          BlocProvider.value(value: _coach),
        ],
        child: BlocListener<AuthCubit, AuthState>(
          // Only when the kind of session changes, not on every profile edit.
          listenWhen: (a, b) =>
              a.runtimeType != b.runtimeType ||
              (a is AuthAuthenticated &&
                  b is AuthAuthenticated &&
                  a.user.hasProfile != b.user.hasProfile),
          listener: _onAuthChanged,
          child: MaterialApp.router(
            title: 'Gym Capo',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            routerConfig: _router,
            // Above every screen, so a milestone reached anywhere gets its
            // moment wherever the user is.
            builder: (context, child) => CelebrationHost(
              feed: widget.milestoneFeed,
              notifier: widget.notifier,
              child: child!,
            ),
          ),
        ),
      ),
    );
  }
}
