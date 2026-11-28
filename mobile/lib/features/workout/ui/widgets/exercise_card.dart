import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/format/format.dart';
import '../../../exercises/ui/exercise_thumb.dart';
import '../../data/workout.dart';
import '../../logic/active_workout_cubit.dart';

/// One exercise in the live workout: the tip from last time, the sets so
/// far, and the buttons to log another set or rate it.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    super.key,
    required this.entry,
    required this.tipLoaded,
    this.suggestion,
    required this.onLogSet,
    required this.onRate,
  });

  final WorkoutEntry entry;
  final bool tipLoaded;
  final Suggestion? suggestion;
  final VoidCallback onLogSet;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final details = [entry.variation, entry.equipmentNote].nonNulls.join(' · ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExerciseThumb(exercise: entry.exercise),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.exercise.name,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (details.isNotEmpty)
                        Text(
                          details,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: muted,
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (_) =>
                      context.read<ActiveWorkoutCubit>().removeExercise(entry),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'remove',
                      child: Text('Remove exercise'),
                    ),
                  ],
                ),
              ],
            ),
            if (tipLoaded) ...[
              const SizedBox(height: 12),
              _Tip(suggestion: suggestion),
            ],
            if (entry.sets.isNotEmpty) const SizedBox(height: 12),
            for (final (i, set) in entry.sets.indexed)
              _SetRow(
                key: ValueKey(set.id),
                number: i + 1,
                set: set,
                onDelete: () =>
                    context.read<ActiveWorkoutCubit>().deleteSet(entry, set),
              ),
            const SizedBox(height: 12),
            if (entry.isDone)
              _DoneBadge(entry: entry)
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: onLogSet,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Log set'),
                    ),
                  ),
                  if (entry.sets.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onRate,
                        child: const Text('Done? Rate it'),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({this.suggestion});

  final Suggestion? suggestion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = suggestion;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: s == null
          ? Text(
              '🧭 First time! Start light and find your groove.',
              style: theme.textTheme.bodyMedium,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Last time (${shortDate(s.lastDate)}): '
                  '${s.lastSets.map((x) => '${kg(x.$1)}×${x.$2}').join(', ')}'
                  '${s.lastDifficulty == null ? '' : ' ${s.lastDifficulty!.emoji}'}',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '🎯 Aim for ${kg(s.weightKg)} × ${s.reps}. ${s.reason}',
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    super.key,
    required this.number,
    required this.set,
    required this.onDelete,
  });

  final int number;
  final WorkoutSet set;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Swipe left to delete a set logged by mistake.
    return Dismissible(
      key: ValueKey('set-${set.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: scheme.error,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: set.isWarmup ? scheme.tertiary : scheme.primary,
              foregroundColor: set.isWarmup
                  ? scheme.onTertiary
                  : scheme.onPrimary,
              child: Text(
                set.isWarmup ? 'W' : '$number',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              set.weightKg == 0
                  ? '${set.reps} reps'
                  : '${kg(set.weightKg)} × ${set.reps}',
              style: theme.textTheme.titleMedium,
            ),
            if (set.isWarmup) ...[
              const SizedBox(width: 8),
              Text('warm-up', style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _DoneBadge extends StatelessWidget {
  const _DoneBadge({required this.entry});

  final WorkoutEntry entry;

  @override
  Widget build(BuildContext context) {
    final d = entry.difficulty!;
    final minutes = entry.durationSeconds == null
        ? ''
        : ' · ${duration(entry.durationSeconds!)} on this one';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondary,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Text(
        '${d.emoji} ${d.label}$minutes',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSecondary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
