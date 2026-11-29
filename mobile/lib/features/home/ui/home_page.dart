import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/day_picker.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../auth/logic/auth_state.dart';
import '../../../core/format/format.dart';
import '../../coach/data/coach.dart';
import '../../coach/logic/coach_cubit.dart';
import '../../coach/logic/plan_cubit.dart';
import '../../food/logic/food_day_cubit.dart';
import '../../food/ui/food_log_page.dart';
import '../../workout/logic/active_workout_cubit.dart';
import '../../workout/ui/widgets/elapsed_label.dart';
import '../../profile/data/profile.dart';

const _coachQuips = [
  'The hardest lift of the day is lifting yourself off the couch.',
  'Leg day is not optional. We checked.',
  'Water, sleep, protein. The holy trinity.',
  'Progress, not perfection. But also, progress.',
  'Muscles grow while you rest. Naps are basically training.',
  'Nobody ever regretted a workout. Except burpees. Everyone regrets burpees.',
  'Small plates still count. Ego is not a muscle.',
];

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  String _greeting(DateTime now) => switch (now.hour) {
    < 12 => 'Morning! The barbell missed you.',
    < 17 => 'Perfect time for an afternoon pump.',
    _ => 'Evening. Even legends need recovery.',
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        // Briefly true while signing out, before the router moves away.
        if (state is! AuthAuthenticated || state.user.profile == null) {
          return const Scaffold();
        }
        final user = state.user;
        final profile = user.profile!;
        final theme = Theme.of(context);
        final now = DateTime.now();
        final dayOfYear = now.difference(DateTime(now.year)).inDays;

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hey ${user.firstName} 👋',
                            style: theme.textTheme.headlineMedium,
                          ),
                          Text(
                            _greeting(now),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('your_data'),
                      tooltip: 'Your data',
                      icon: const Icon(Icons.shield_outlined),
                      onPressed: () => context.push(Routes.account),
                    ),
                    IconButton(
                      tooltip: 'Sign out',
                      icon: const Icon(Icons.logout_rounded),
                      onPressed: () => context.read<AuthCubit>().logout(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _TrainCard(
                  isTrainingDay: profile.trainingDays.contains(now.weekday),
                ),
                const SizedBox(height: 16),
                const _FoodCard(),
                const SizedBox(height: 16),
                _MissionCard(profile: profile),
                const SizedBox(height: 16),
                _WeekCard(days: profile.trainingDays, today: now.weekday),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    key: const Key('home_review_card'),
                    leading: const Text('📊', style: TextStyle(fontSize: 28)),
                    title: const Text('Your week in review'),
                    subtitle: const Text(
                      'Workouts, weight, food and steps, in one look',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(Routes.review),
                  ),
                ),
                const SizedBox(height: 16),
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  // A fixed tile height (rather than a width:height ratio)
                  // so text never gets squeezed on narrow phones.
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 104,
                  ),
                  children: [
                    _StatTile('🎂', 'Age', '${profile.age}'),
                    _StatTile('📏', 'Height', '${profile.heightCm.round()} cm'),
                    // Today's weight and its trend live on the Progress tab.
                    _StatTile('⚖️', 'Start', _kg(profile.startWeightKg)),
                    _StatTile(
                      '🏁',
                      'Target',
                      profile.targetWeightKg == null
                          ? 'Not set'
                          : _kg(profile.targetWeightKg!),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    leading: const Text('💡', style: TextStyle(fontSize: 28)),
                    title: const Text('Coach says'),
                    subtitle: Text(_coachQuips[dayOfYear % _coachQuips.length]),
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: () => context.push(Routes.editProfile),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Edit profile'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Today's plan from the coach, or "jump back in" when a workout is running.
class _TrainCard extends StatelessWidget {
  const _TrainCard({required this.isTrainingDay});

  final bool isTrainingDay;

  void _askWhy(BuildContext context) {
    context.read<CoachCubit>().send('What should I do today?');
    context.go(Routes.coach);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ink = text.bodyLarge?.copyWith(color: Brand.ink);
    return BlocListener<ActiveWorkoutCubit, ActiveWorkoutState>(
      // A finished workout changes today's plan to "done".
      listenWhen: (a, b) => b is WorkoutFinished,
      listener: (context, _) => context.read<PlanCubit>().load(),
      child: BlocBuilder<ActiveWorkoutCubit, ActiveWorkoutState>(
        builder: (context, workout) {
          final running = workout is WorkoutRunning ? workout.workout : null;
          final plan = context.watch<PlanCubit>().state.data;
          return Container(
            key: const Key('plan_card'),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Brand.lime,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (running == null)
                  Text(
                    "TODAY'S PLAN",
                    style: text.labelLarge?.copyWith(
                      color: Brand.ink.withValues(alpha: 0.6),
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                Text(
                  running != null
                      ? '🔥 Workout in progress'
                      : plan != null && plan.headline.isNotEmpty
                      ? plan.headline
                      : isTrainingDay
                      ? "Today's a gym day 💪"
                      : 'Rest day… or is it? 😏',
                  style: text.titleLarge?.copyWith(color: Brand.ink),
                ),
                const SizedBox(height: 4),
                if (running != null)
                  ElapsedLabel(
                    since: running.startedAt,
                    style: text.headlineMedium?.copyWith(color: Brand.ink),
                  )
                else if (plan != null)
                  ..._planLines(plan, ink)
                else
                  Text(
                    isTrainingDay
                        ? 'The weights miss you. Go say hi.'
                        : 'Rest is training too. But a walk never hurt anyone.',
                    style: ink,
                  ),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.ink,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => context.go(Routes.train),
                  child: Text(
                    running != null ? 'Jump back in' : 'Start a workout',
                  ),
                ),
                if (running == null && plan != null)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Brand.ink),
                    onPressed: () => _askWhy(context),
                    child: const Text('Why this plan? Ask the coach 💬'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _planLines(
    TodayPlan plan,
    TextStyle? style,
  ) => switch (plan.type) {
    PlanType.training => [
      for (final e in plan.exercises)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '• ${e.name}  ${e.sets} × ${e.reps}'
            '${e.weightKg != null && e.weightKg! > 0 ? ' · ${kg(e.weightKg!)}' : ''}',
            style: style,
          ),
        ),
    ],
    PlanType.rest => [
      Text(
        'Steps: ${thousands(plan.stepsToday)} of ${thousands(plan.stepGoal)}. '
        'A walk would be lovely.',
        style: style,
      ),
    ],
    PlanType.done => [
      Text('Done for today. Recover like a pro 💤', style: style),
    ],
    PlanType.noProfile => const [],
  };
}

/// Today's calories and protein; tap for the full food log.
class _FoodCard extends StatelessWidget {
  const _FoodCard();

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<FoodDayCubit>();
    final day = cubit.state.data;
    Future<void> open() async {
      await context.push(Routes.food);
      await cubit.load(); // what was logged there shows here
    }

    if (day == null) {
      return Card(
        child: ListTile(
          leading: const Text('🍽️', style: TextStyle(fontSize: 28)),
          title: const Text('Food today'),
          subtitle: const Text('Tap to log a meal'),
          onTap: open,
        ),
      );
    }
    return InkWell(
      key: const Key('home_food_card'),
      borderRadius: BorderRadius.circular(24),
      onTap: open,
      child: FoodSummaryCard(day: day, compact: true),
    );
  }
}

String _kg(double v) => '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} kg';

class _MissionCard extends StatelessWidget {
  const _MissionCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: Brand.heroGradient,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR MISSION',
                      style: text.labelLarge?.copyWith(
                        color: Colors.white70,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.goal.label,
                      style: text.headlineMedium?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.goal.tagline,
                      style: text.bodyLarge?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              Text(profile.goal.emoji, style: const TextStyle(fontSize: 56)),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pill('🗓️ ${profile.trainingDaysPerWeek} days a week'),
              _Pill('${profile.experience.emoji} ${profile.experience.label}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Brand.lime,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Brand.ink, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.days, required this.today});

  final List<int> days;
  final int today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your training week', style: theme.textTheme.titleMedium),
            Text(
              'Lime days are gym days. Today wears the ring.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var d = 1; d <= 7; d++)
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: days.contains(d)
                          ? Brand.lime
                          : scheme.surfaceContainerHigh,
                      border: d == today
                          ? Border.all(color: scheme.primary, width: 3)
                          : null,
                    ),
                    child: Text(
                      weekdayLetters[d - 1],
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: days.contains(d) ? Brand.ink : scheme.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.emoji, this.label, this.value);

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$emoji  $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: theme.textTheme.headlineSmall),
            ),
          ],
        ),
      ),
    );
  }
}
