import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/ui/account_page.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/auth/logic/auth_form_cubit.dart';
import '../../features/auth/logic/auth_state.dart';
import '../../features/auth/ui/sign_in_page.dart';
import '../../features/auth/ui/sign_up_page.dart';
import '../../features/auth/ui/splash_page.dart';
import '../../features/auth/ui/welcome_page.dart';
import '../../features/health_check/data/health_repository.dart';
import '../../features/health_check/logic/health_cubit.dart';
import '../../features/health_check/ui/health_page.dart';
import '../../features/exercises/data/exercise_repository.dart';
import '../../features/food/data/food_repository.dart';
import '../../features/food/logic/food_day_cubit.dart';
import '../../features/food/ui/food_log_page.dart';
import '../../features/exercises/logic/exercise_library_cubit.dart';
import '../../features/exercises/ui/exercise_detail_page.dart';
import '../../features/exercises/ui/exercise_library_page.dart';
import '../../features/body/data/body.dart';
import '../../features/body/data/body_repository.dart';
import '../../features/body/logic/body_cubits.dart';
import '../../features/body/ui/body_photos_page.dart';
import '../../features/body/ui/compare_page.dart';
import '../../features/body/ui/lifestyle_page.dart';
import '../../features/calendar/logic/calendar_cubit.dart';
import '../../features/coach/data/coach_repository.dart';
import '../../features/coach/logic/plan_cubit.dart';
import '../../features/coach/ui/coach_page.dart';
import '../../features/calendar/ui/calendar_page.dart';
import '../../features/history/logic/history_cubit.dart';
import '../../features/history/ui/history_page.dart';
import '../../features/history/ui/workout_detail_page.dart';
import '../../features/home/ui/home_page.dart';
import '../../features/shell/app_shell.dart';
import '../../features/workout/data/workout_repository.dart';
import '../../features/workout/ui/train_page.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/profile/logic/profile_form_cubit.dart';
import '../../features/profile/ui/profile_wizard_page.dart';
import '../../features/progress/data/milestone_feed.dart';
import '../../features/progress/data/phone_health.dart';
import '../../features/progress/data/progress_repository.dart';
import '../../features/progress/logic/progress_cubits.dart';
import '../../features/progress/ui/progress_page.dart';
import '../../features/exercises/data/exercise.dart';
import '../../features/form_check/data/form_check.dart';
import '../../features/form_check/logic/form_check_cubit.dart';
import '../../features/form_check/ui/form_check_page.dart';
import '../../features/review/data/review_repository.dart';
import '../../features/review/logic/review_cubit.dart';
import '../../features/review/ui/review_page.dart';
import '../../features/routines/data/routine_repository.dart';
import '../../features/routines/logic/import_cubit.dart';
import '../../features/routines/logic/routines_cubit.dart';
import '../../features/routines/ui/import_page.dart';
import '../../features/scan/data/scan_repository.dart';
import '../../features/scan/logic/equipment_scan_cubit.dart';
import '../../features/scan/logic/meal_scan_cubit.dart';
import '../../features/scan/ui/equipment_scan_page.dart';
import '../../features/scan/ui/meal_scan_page.dart';
import '../../features/trainer/data/trainer.dart';
import '../../features/trainer/data/trainer_repository.dart';
import '../../features/trainer/logic/chat_cubit.dart';
import '../../features/trainer/logic/client_progress_cubit.dart';
import '../../features/trainer/logic/clients_cubit.dart';
import '../../features/trainer/logic/coaching_cubit.dart';
import '../../features/trainer/logic/connect_cubit.dart';
import '../../features/trainer/ui/client_page.dart';
import '../../features/trainer/ui/connect_page.dart';
import '../../features/trainer/ui/member_chat_page.dart';
import '../../features/trainer/ui/trainer_home_page.dart';
import '../realtime/live.dart';
import 'stream_listenable.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const editProfile = '/profile/edit';
  static const status = '/status';
  static const train = '/train';
  static const coach = '/coach';
  static const progress = '/progress';
  static const calendar = '/calendar';
  static const allWorkouts = '/calendar/all';
  static String workout(int id) => '/calendar/$id';
  static const library = '/library';
  static const pickExercise = '/pick-exercise';
  static const food = '/food';
  static const bodyPhotos = '/body-photos';
  static const comparePhotos = '/body-photos/compare';
  static const lifestyle = '/lifestyle';
  static const scanEquipment = '/scan/equipment';
  static const scanMeal = '/scan/meal';
  static const importWorkout = '/import';
  static const review = '/review';
  static const formCheck = '/form-check';
  static const account = '/account';
  static const trainerConnect = '/trainer/connect';
  static const trainerChat = '/trainer/chat';
  static const clients = '/clients';
  static String client(int linkId) => '/clients/$linkId';
}

/// Where the user should be, given who they are and where they're going.
/// Returns null to let them through. Kept free of widgets so it can be
/// tested as a plain function.
String? authRedirect(AuthState auth, String location) {
  switch (auth) {
    case AuthUnknown():
      return location == Routes.splash ? null : Routes.splash;

    case AuthUnauthenticated():
      const open = {
        Routes.welcome,
        Routes.login,
        Routes.register,
        Routes.status,
      };
      return open.contains(location) ? null : Routes.welcome;

    case AuthAuthenticated(:final user):
      if (location == Routes.status || location == Routes.account) {
        return null;
      }
      // Trainers have their own corner of the app and no body profile.
      if (user.isTrainer) {
        return location.startsWith(Routes.clients) ? null : Routes.clients;
      }
      if (location.startsWith(Routes.clients)) return Routes.home;
      if (!user.hasProfile) {
        return location == Routes.onboarding ? null : Routes.onboarding;
      }
      const entryScreens = {
        Routes.splash,
        Routes.welcome,
        Routes.login,
        Routes.register,
        Routes.onboarding,
      };
      return entryScreens.contains(location) ? Routes.home : null;
  }
}

/// The signed-in user's id. Only called while building screens that need a
/// session, which the redirect guarantees.
int _meId(AuthCubit auth) => (auth.state as AuthAuthenticated).user.id;

GoRouter createRouter(AuthCubit auth) {
  return GoRouter(
    initialLocation: Routes.splash,
    // Re-run redirect every time the session changes (sign in, sign out,
    // token expired, profile saved).
    refreshListenable: StreamListenable(auth.stream),
    redirect: (context, state) =>
        authRedirect(auth.state, state.matchedLocation),
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: Routes.welcome,
        builder: (context, state) => const WelcomePage(),
      ),
      GoRoute(
        path: Routes.login,
        // The form cubit is created with the screen and closed when the
        // screen goes away, so each visit starts clean.
        builder: (context, state) => BlocProvider(
          create: (context) => AuthFormCubit(context.read<AuthRepository>()),
          child: const SignInPage(),
        ),
      ),
      GoRoute(
        path: Routes.register,
        builder: (context, state) => BlocProvider(
          create: (context) => AuthFormCubit(context.read<AuthRepository>()),
          child: const SignUpPage(),
        ),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              ProfileFormCubit(context.read<ProfileRepository>()),
          child: const ProfileWizardPage(),
        ),
      ),
      // The five tabs. Each branch keeps its own back stack, so leaving the
      // Library mid-scroll and coming back finds it where you left it.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (context, state) => MultiBlocProvider(
                  providers: [
                    BlocProvider(
                      create: (context) =>
                          PlanCubit(context.read<CoachRepository>())..load(),
                    ),
                    BlocProvider(
                      create: (context) =>
                          FoodDayCubit(context.read<FoodRepository>())..load(),
                    ),
                  ],
                  child: const HomePage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.train,
                builder: (context, state) => BlocProvider(
                  create: (context) =>
                      RoutinesCubit(context.read<RoutineRepository>())..load(),
                  child: const TrainPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.coach,
                builder: (context, state) => BlocProvider(
                  create: (context) => CoachingCubit(
                    context.read<TrainerRepository>(),
                    context.read<Live>(),
                    meId: _meId(auth),
                  )..load(),
                  child: const CoachPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.progress,
                builder: (context, state) {
                  final repo = context.read<ProgressRepository>();
                  return MultiBlocProvider(
                    providers: [
                      BlocProvider(create: (_) => WeightCubit(repo)..load()),
                      BlocProvider(create: (_) => StepsCubit(repo)..load()),
                      BlocProvider(
                        create: (_) =>
                            MilestonesCubit(repo, context.read<MilestoneFeed>())
                              ..load(),
                      ),
                      BlocProvider(
                        create: (_) =>
                            HealthSyncCubit(context.read<PhoneHealth>(), repo),
                      ),
                    ],
                    child: const ProgressPage(),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.calendar,
                builder: (context, state) => BlocProvider(
                  create: (context) =>
                      CalendarCubit(context.read<ProgressRepository>())..load(),
                  child: const CalendarPage(),
                ),
                routes: [
                  // Before ':id', which would otherwise try to read "all"
                  // as a number.
                  GoRoute(
                    path: 'all',
                    builder: (context, state) => BlocProvider(
                      create: (context) =>
                          HistoryCubit(context.read<WorkoutRepository>())
                            ..refresh(),
                      child: const HistoryPage(),
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => WorkoutDetailPage(
                      workoutId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.food,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              FoodDayCubit(context.read<FoodRepository>())..load(),
          child: const FoodLogPage(),
        ),
      ),
      GoRoute(
        path: Routes.bodyPhotos,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              BodyPhotosCubit(context.read<BodyRepository>())..load(),
          child: const BodyPhotosPage(),
        ),
        routes: [
          GoRoute(
            path: 'compare',
            // The two photos travel with the navigation ("extra"); they're
            // already loaded, so there's nothing to fetch by id.
            builder: (context, state) {
              final pair = state.extra! as List<BodyPhoto>;
              return ComparePage(before: pair[0], after: pair[1]);
            },
          ),
        ],
      ),
      GoRoute(
        path: Routes.lifestyle,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              LifestyleCubit(context.read<BodyRepository>())..load(),
          child: const LifestylePage(),
        ),
      ),
      // A shared workout video → a routine. "extra" may carry the link.
      GoRoute(
        path: Routes.importWorkout,
        builder: (context, state) => BlocProvider(
          create: (context) => ImportCubit(context.read<RoutineRepository>()),
          child: ImportPage(initialUrl: state.extra as String?),
        ),
      ),
      // The human trainer, member side. The Coach tab's CoachingCubit travels
      // as "extra" so the card there updates as you connect or chat.
      GoRoute(
        path: Routes.trainerConnect,
        builder: (context, state) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: state.extra! as CoachingCubit),
            BlocProvider(
              create: (context) =>
                  ConnectCubit(context.read<TrainerRepository>()),
            ),
          ],
          child: const ConnectPage(),
        ),
      ),
      GoRoute(
        path: Routes.trainerChat,
        builder: (context, state) {
          final coaching = state.extra! as CoachingCubit;
          return MultiBlocProvider(
            providers: [
              BlocProvider.value(value: coaching),
              BlocProvider(
                create: (context) => ChatCubit(
                  context.read<TrainerRepository>(),
                  context.read<Live>(),
                  linkId: coaching.state.data!.id,
                  meId: coaching.meId,
                )..open(),
              ),
            ],
            child: const MemberChatPage(),
          );
        },
      ),
      // The trainer's side: their clients, then one client's chat and
      // shared numbers.
      GoRoute(
        path: Routes.clients,
        builder: (context, state) => BlocProvider(
          create: (context) => ClientsCubit(
            context.read<TrainerRepository>(),
            context.read<Live>(),
            meId: _meId(auth),
          )..load(),
          child: const TrainerHomePage(),
        ),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final (clients, client) =
                  state.extra! as (ClientsCubit, ClientCard);
              return MultiBlocProvider(
                providers: [
                  BlocProvider.value(value: clients),
                  BlocProvider(
                    create: (context) => ChatCubit(
                      context.read<TrainerRepository>(),
                      context.read<Live>(),
                      linkId: client.linkId,
                      meId: clients.meId,
                    )..open(),
                  ),
                  BlocProvider(
                    create: (context) => ClientProgressCubit(
                      context.read<TrainerRepository>(),
                      context.read<Live>(),
                      linkId: client.linkId,
                    )..load(),
                  ),
                ],
                child: ClientPage(client: client, clients: clients),
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: Routes.account,
        builder: (context, state) => const AccountPage(),
      ),
      GoRoute(
        path: Routes.review,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              ReviewCubit(context.read<ReviewRepository>())..load(),
          child: const ReviewPage(),
        ),
      ),
      // The exercise travels as "extra".
      GoRoute(
        path: Routes.formCheck,
        builder: (context, state) => BlocProvider(
          create: (context) => FormCheckCubit(
            context.read<FormCheckRepository>(),
            state.extra! as Exercise,
          ),
          child: const FormCheckPage(),
        ),
      ),
      // The camera. The photo's path (and, for a meal, where the food
      // goes) travels as "extra"; each visit scans once, straight away.
      GoRoute(
        path: Routes.scanEquipment,
        builder: (context, state) => BlocProvider(
          create: (context) => EquipmentScanCubit(
            context.read<ScanRepository>(),
            state.extra! as String,
          )..scan(),
          child: const EquipmentScanPage(),
        ),
      ),
      GoRoute(
        path: Routes.scanMeal,
        builder: (context, state) {
          final args = state.extra! as MealScanArgs;
          return BlocProvider(
            create: (context) => MealScanCubit(
              context.read<ScanRepository>(),
              context.read<FoodRepository>(),
              photoPath: args.photoPath,
              date: args.date,
              meal: args.meal,
            )..scan(),
            child: const MealScanPage(),
          );
        },
      ),
      // The exercise library, opened from the Train tab.
      GoRoute(
        path: Routes.library,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              ExerciseLibraryCubit(context.read<ExerciseRepository>())..init(),
          child: const ExerciseLibraryPage(),
        ),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) => ExerciseDetailPage(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      ),
      // Full screen above the tabs; returns the chosen Exercise via pop().
      GoRoute(
        path: Routes.pickExercise,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              ExerciseLibraryCubit(context.read<ExerciseRepository>())..init(),
          child: const ExerciseLibraryPage(picker: true),
        ),
      ),
      GoRoute(
        path: Routes.editProfile,
        builder: (context, state) {
          final session = auth.state;
          return BlocProvider(
            create: (context) =>
                ProfileFormCubit(context.read<ProfileRepository>()),
            child: ProfileWizardPage(
              initial: session is AuthAuthenticated
                  ? session.user.profile
                  : null,
            ),
          );
        },
      ),
      GoRoute(
        path: Routes.status,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              HealthCubit(context.read<HealthRepository>())..load(),
          child: const HealthPage(),
        ),
      ),
    ],
  );
}
