import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../data/review.dart';
import '../logic/review_cubit.dart';
import 'review_sections.dart';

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
                ReviewTraining(review: r),
                ReviewWeight(review: r),
                ReviewFood(review: r),
                ReviewSteps(review: r),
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

class _Changes extends StatelessWidget {
  const _Changes({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final theme = Theme.of(context);
    return ReviewSection(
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
