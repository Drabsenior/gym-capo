import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/format/format.dart';
import '../../../core/theme/app_theme.dart';
import '../data/review.dart';

// The number cards of a weekly review. Shared with the trainer's view of a
// client, so both see the same week the same way.

class ReviewSection extends StatelessWidget {
  const ReviewSection({
    super.key,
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

class BigNumber extends StatelessWidget {
  const BigNumber(this.value, this.label, {super.key});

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

class ReviewTraining extends StatelessWidget {
  const ReviewTraining({super.key, required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final maxSets = r.byMuscle.fold<int>(1, (m, x) => max(m, x.sets));
    return ReviewSection(
      emoji: '🏋️',
      title: 'Training',
      children: [
        Row(
          children: [
            Expanded(
              child: BigNumber(
                r.plannedPerWeek > 0
                    ? '${r.workouts} of ${r.plannedPerWeek}'
                    : '${r.workouts}',
                'workouts (${r.previousWorkouts} the week before)',
                key: const Key('review_workouts'),
              ),
            ),
            Expanded(child: BigNumber('${r.sets}', 'working sets')),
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

class ReviewWeight extends StatelessWidget {
  const ReviewWeight({super.key, required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    if (r.weightAverage == null) {
      return const ReviewSection(
        emoji: '⚖️',
        title: 'Weight',
        children: [Text('No weigh-ins this week.')],
      );
    }
    return ReviewSection(
      emoji: '⚖️',
      title: 'Weight',
      children: [
        BigNumber(kg(r.weightAverage!), 'average this week'),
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

class ReviewFood extends StatelessWidget {
  const ReviewFood({super.key, required this.review, this.someoneElse = false});

  final WeeklyReview review;

  /// A trainer looking at a client's week: "their", not "your".
  final bool someoneElse;

  @override
  Widget build(BuildContext context) {
    final r = review;
    if (r.foodDays == 0) {
      return const ReviewSection(
        emoji: '🍽️',
        title: 'Food',
        children: [Text('Nothing logged this week.')],
      );
    }
    return ReviewSection(
      emoji: '🍽️',
      title: 'Food',
      children: [
        Row(
          children: [
            Expanded(
              child: BigNumber(
                thousands(r.kcalAverage ?? 0),
                'kcal a day${r.kcalTarget == null ? '' : ' (target ${thousands(r.kcalTarget!)})'}',
              ),
            ),
            Expanded(
              child: BigNumber(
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
              someoneElse
                  ? '🛡️ That\'s below their safe minimum. Eating this little costs '
                        'muscle and energy: worth a gentle word.'
                  : '🛡️ That\'s below the safe minimum for you. Eating this little costs '
                        'muscle and energy: aim for at least ${thousands(r.kcalTarget ?? 0)} kcal.',
            ),
          ),
      ],
    );
  }
}

class ReviewSteps extends StatelessWidget {
  const ReviewSteps({super.key, required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    return ReviewSection(
      emoji: '👟',
      title: 'Steps',
      children: [
        if (r.stepsAverage == null)
          const Text('No steps this week.')
        else ...[
          BigNumber(thousands(r.stepsAverage!), 'steps a day on average'),
          Text(
            'Goal of ${thousands(r.stepGoal)} hit on ${days(r.stepDaysHit)}',
          ),
        ],
      ],
    );
  }
}
