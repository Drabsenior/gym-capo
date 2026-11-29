import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../data/review.dart';
import '../logic/review_cubit.dart';

/// The week in one look: the summary in words, then the numbers behind it.
class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReviewCubit>();
    return Scaffold(
      appBar: AppBar(title: const Text('Your week')),
      body: BlocBuilder<ReviewCubit, Loadable<WeeklyReview>>(
        builder: (context, state) {
          final r = state.data;
          if (r == null) {
            return Center(
              child: state.error != null
                  ? Text(state.error!.message, textAlign: TextAlign.center)
                  : const _Writing(),
            );
          }
          return RefreshIndicator(
            onRefresh: () => cubit.load(day: r.weekStart),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous week',
                      onPressed: state.loading ? null : cubit.previous,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            '${dayMonth(r.weekStart)} – ${dayMonth(r.weekEnd)}',
                            key: const Key('review_week'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (!r.complete)
                            Text(
                              'So far',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next week',
                      onPressed: state.loading || r.nextWeek == null
                          ? null
                          : cubit.next,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                if (state.loading) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                _Summary(review: r),
                const SizedBox(height: 12),
                _Training(review: r),
                _Weight(review: r),
                _Food(review: r),
                _Steps(review: r),
                if (r.started.isNotEmpty ||
                    r.stopped.isNotEmpty ||
                    r.alongside.isNotEmpty)
                  _Changes(review: r),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Writing extends StatelessWidget {
  const _Writing();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircularProgressIndicator(),
      SizedBox(height: 16),
      Text('Adding up your week… 🧮'),
    ],
  );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: Brand.heroGradient,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            review.summary,
            key: const Key('review_summary'),
            style: text.bodyLarge?.copyWith(color: Colors.white, height: 1.4),
          ),
          const SizedBox(height: 12),
          Text(
            review.byAi
                ? '✍️ Written by AI · every number checked against your data'
                : '📝 Your numbers, in plain words',
            style: text.bodySmall?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.emoji,
    required this.title,
    required this.children,
  });

  final String emoji;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$emoji  $title',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label, {super.key});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: text.headlineSmall),
        Text(label, style: text.bodySmall),
      ],
    );
  }
}

class _Training extends StatelessWidget {
  const _Training({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final maxSets = r.byMuscle.fold<int>(1, (m, x) => max(m, x.sets));
    return _Section(
      emoji: '🏋️',
      title: 'Training',
      children: [
        Row(
          children: [
            Expanded(
              child: _Big(
                r.plannedPerWeek > 0
                    ? '${r.workouts} of ${r.plannedPerWeek}'
                    : '${r.workouts}',
                'workouts (${r.previousWorkouts} the week before)',
                key: const Key('review_workouts'),
              ),
            ),
            Expanded(child: _Big('${r.sets}', 'working sets')),
          ],
        ),
        if (r.volumeKg > 0) ...[
          const SizedBox(height: 8),
          Text('${thousands(r.volumeKg)} kg moved in total'),
        ],
        for (final m in r.byMuscle)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                SizedBox(width: 80, child: Text(m.muscle)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: m.sets / maxSets,
                      minHeight: 10,
                      color: Brand.violetBright,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHigh,
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text('${m.sets} sets', textAlign: TextAlign.end),
                ),
              ],
            ),
          ),
        for (final pr in r.records)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '🏆 ${pr.exercise}: estimated max ${kg(pr.estimatedMaxKg)} '
              '(was ${kg(pr.previousKg)})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
      ],
    );
  }
}

class _Weight extends StatelessWidget {
  const _Weight({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    if (r.weightAverage == null) {
      return const _Section(
        emoji: '⚖️',
        title: 'Weight',
        children: [Text('No weigh-ins this week.')],
      );
    }
    return _Section(
      emoji: '⚖️',
      title: 'Weight',
      children: [
        _Big(kg(r.weightAverage!), 'average this week'),
        if (r.weightChange != null)
          Text(
            r.weightChange!.direction == 'no change'
                ? 'Same as the week before'
                : '${r.weightChange!.direction} ${kg(r.weightChange!.kg)} on the week before',
          ),
        if (r.goalReached)
          const Text('Target reached 🎉')
        else if (r.toGoal != null && r.targetKg != null)
          Text(
            '${kg(r.toGoal!.kg)} ${r.toGoal!.direction} to reach ${kg(r.targetKg!)}',
          ),
      ],
    );
  }
}

class _Food extends StatelessWidget {
  const _Food({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    if (r.foodDays == 0) {
      return const _Section(
        emoji: '🍽️',
        title: 'Food',
        children: [Text('Nothing logged this week.')],
      );
    }
    return _Section(
      emoji: '🍽️',
      title: 'Food',
      children: [
        Row(
          children: [
            Expanded(
              child: _Big(
                thousands(r.kcalAverage ?? 0),
                'kcal a day${r.kcalTarget == null ? '' : ' (target ${thousands(r.kcalTarget!)})'}',
              ),
            ),
            Expanded(
              child: _Big(
                '${r.proteinAverage ?? 0} g',
                'protein a day${r.proteinTarget == null ? '' : ' (target ${r.proteinTarget})'}',
              ),
            ),
          ],
        ),
        Text('Logged on ${days(r.foodDays)}'),
        if (r.belowSafeMinimum)
          Container(
            key: const Key('review_safe_minimum'),
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Brand.sun.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '🛡️ That\'s below the safe minimum for you. Eating this little costs '
              'muscle and energy: aim for at least ${thousands(r.kcalTarget ?? 0)} kcal.',
            ),
          ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    return _Section(
      emoji: '👟',
      title: 'Steps',
      children: [
        if (r.stepsAverage == null)
          const Text('No steps this week.')
        else ...[
          _Big(thousands(r.stepsAverage!), 'steps a day on average'),
          Text(
            'Goal of ${thousands(r.stepGoal)} hit on ${days(r.stepDaysHit)}',
          ),
        ],
      ],
    );
  }
}

class _Changes extends StatelessWidget {
  const _Changes({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final theme = Theme.of(context);
    return _Section(
      emoji: '💊',
      title: 'Supplements & diet',
      children: [
        if (r.started.isNotEmpty) Text('Started: ${r.started.join(', ')}'),
        if (r.stopped.isNotEmpty) Text('Stopped: ${r.stopped.join(', ')}'),
        for (final a in r.alongside)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${a.name} · since ${dayMonth(a.since)} (${days(a.days)})',
                  style: theme.textTheme.titleSmall,
                ),
                if (a.weight != null)
                  Text(
                    'Weight ${a.weight!.direction == 'no change' ? 'unchanged' : '${a.weight!.direction} ${kg(a.weight!.kg)}'}',
                  ),
                if (a.workoutsBefore != null && a.workoutsSince != null)
                  Text(
                    'Workouts a week: ${a.workoutsBefore} before → ${a.workoutsSince} since',
                  ),
              ],
            ),
          ),
        if (r.alongside.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'These happened at the same time as the change. That doesn\'t mean the change caused them.',
              key: const Key('review_correlation_note'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
      ],
    );
  }
}
