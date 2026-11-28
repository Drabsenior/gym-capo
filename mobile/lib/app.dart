import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/logic/auth_cubit.dart';
import 'features/health_check/data/health_repository.dart';
import 'features/profile/data/profile_repository.dart';

class GymCapoApp extends StatefulWidget {
  const GymCapoApp({
    super.key,
    required this.authRepository,
    required this.profileRepository,
    required this.healthRepository,
  });

  // Passed in rather than built here, so tests can hand in fakes.
  final AuthRepository authRepository;
  final ProfileRepository profileRepository;
  final HealthRepository healthRepository;

  @override
  State<GymCapoApp> createState() => _GymCapoAppState();
}

class _GymCapoAppState extends State<GymCapoApp> {
  // Created once for the app's lifetime. Building them in build() would make
  // a new router (and lose navigation) on every rebuild.
  late final AuthCubit _auth = AuthCubit(widget.authRepository)..restore();
  late final GoRouter _router = createRouter(_auth);

  @override
  void dispose() {
    _router.dispose();
    _auth.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.authRepository),
        RepositoryProvider.value(value: widget.profileRepository),
        RepositoryProvider.value(value: widget.healthRepository),
      ],
      child: BlocProvider.value(
        value: _auth,
        child: MaterialApp.router(
          title: 'Gym Capo',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          routerConfig: _router,
        ),
      ),
    );
  }
}
