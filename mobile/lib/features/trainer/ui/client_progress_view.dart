import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/state/loadable.dart';
import '../../review/ui/review_sections.dart';
import '../data/trainer.dart';
import '../logic/client_progress_cubit.dart';

/// The client's week, only the parts they switched on.
class ClientProgressView extends StatelessWidget {
  const ClientProgressView({super.key});

  static const _goals = {
    'lose_fat': 'Lose fat',
    'build_muscle': 'Build muscle',
    'get_stronger': 'Get stronger',
    'stay_fit': 'Stay fit',
  };

  static const _pace = {
    'on_track': 'on track ✅',
    'too_fast': 'faster than is healthy ⚠️',
    'stalled': 'stalled',
    'off_track': 'heading the wrong way',
    'reached': 'target reached 🎉',
  };

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ClientProgressCubit>();
    return BlocBuilder<ClientProgressCubit, Loadable<ClientProgress>>(
      builder: (context, state) {
        final p = state.data;
        if (p == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: state.error == null
                  ? const CircularProgressIndicator()
                  : Text(
                      state.error!.statusCode == 404
                          ? 'This coaching has ended, so their numbers are private again.'
                          : state.error!.message,
                      key: const Key('progress_error'),
                      textAlign: TextAlign.center,
                    ),
            ),
          );
        }
        final first = p.name.split(' ').first;
        final theme = Theme.of(context);
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text(
                'This week · ${dayMonth(p.week.weekStart)} – ${dayMonth(p.week.weekEnd)}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _Shared('🏋️ Workouts', p.sharing.workouts),
                  _Shared('⚖️ Weight', p.sharing.weight),
                  _Shared('🍽️ Food', p.sharing.food),
                ],
              ),
              if (!p.sharing.any)
                Padding(
                  key: const Key('progress_nothing_shared'),
                  padding: const EdgeInsets.only(top: 32),
                  child: Text(
                    '$first hasn\'t shared any numbers yet. Ask nicely 🙂\n'
                    'They choose what you see, from their chat screen.',
                    textAlign: TextAlign.center,
                  ),
                ),
              if (p.sharing.workouts) ...[
                ReviewTraining(review: p.week),
                if (p.recentWorkouts.isNotEmpty)
                  ReviewSection(
                    emoji: '🗓️',
                    title: 'Recent workouts',
                    children: [
                      for (final w in p.recentWorkouts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${w.name} · ${shortDate(w.date)} · ${w.minutes} min',
                                style: theme.textTheme.titleSmall,
                              ),
                              for (final l in w.lines) Text(l),
                            ],
                          ),
                        ),
                    ],
                  ),
                ReviewSteps(review: p.week),
              ],
              if (p.sharing.weight) ...[
                ReviewWeight(review: p.week),
                if (p.goal != null || p.pace != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Text(
                      [
                        if (p.goal != null) 'Goal: ${_goals[p.goal] ?? p.goal}',
                        if (p.latestKg != null) 'latest ${kg(p.latestKg!)}',
                        if (p.pace != null) _pace[p.pace] ?? p.pace!,
                      ].join(' · '),
                      key: const Key('progress_goal'),
                    ),
                  ),
              ],
              if (p.sharing.food) ReviewFood(review: p.week, someoneElse: true),
            ],
          ),
        );
      },
    );
  }
}

class _Shared extends StatelessWidget {
  const _Shared(this.label, this.on);

  final String label;
  final bool on;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(on ? label : '$label · private'),
    avatar: Icon(on ? Icons.visibility_rounded : Icons.lock_rounded, size: 16),
  );
}
