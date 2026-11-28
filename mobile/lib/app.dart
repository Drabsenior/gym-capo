import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/notifications/rest_notifier.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/time/clock.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/logic/auth_cubit.dart';
import 'features/auth/logic/auth_state.dart';
import 'features/exercises/data/exercise_repository.dart';
import 'features/health_check/data/health_repository.dart';
import 'features/profile/data/profile_repository.dart';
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
    required this.restNotifier,
    this.clock = const SystemClock(),
  });

  // Passed in rather than built here, so tests can hand in fakes.
  final AuthRepository authRepository;
  final ProfileRepository profileRepository;
  final HealthRepository healthRepository;
  final ExerciseRepository exerciseRepository;
  final WorkoutRepository workoutRepository;
  final RestNotifier restNotifier;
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
    widget.restNotifier,
  );
  late final RestTimerCubit _rest = RestTimerCubit(
    widget.clock,
    widget.restNotifier,
  );
  late final GoRouter _router = createRouter(_auth);

  @override
  void dispose() {
    _router.dispose();
    _rest.close();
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
      case AuthUnauthenticated():
        _rest.skip();
        _workout.reset();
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
        RepositoryProvider<Clock>.value(value: widget.clock),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _auth),
          BlocProvider.value(value: _workout),
          BlocProvider.value(value: _rest),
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
          ),
        ),
      ),
    );
  }
}
