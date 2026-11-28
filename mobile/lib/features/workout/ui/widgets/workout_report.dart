import 'package:flutter/material.dart';

import '../../../../core/format/format.dart';
import '../../../exercises/ui/exercise_thumb.dart';
import '../../data/workout.dart';

/// Totals and per-exercise breakdown. Used by the finish screen and by
/// History.
class WorkoutReport extends StatelessWidget {
  const WorkoutReport({super.key, required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = workout.summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 96,
          ),
          children: [
            _Stat('⏱️', 'Time', duration(s.durationSeconds)),
            _Stat('🏋️', 'Exercises', '${s.exercises}'),
            _Stat('✅', 'Sets', '${s.sets}'),
            _Stat('📦', 'Volume', '${thousands(s.volumeKg)} kg'),
          ],
        ),
        const SizedBox(height: 20),
        for (final entry in workout.entries)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              leading: ExerciseThumb(exercise: entry.exercise, size: 44),
              title: Text(
                entry.exercise.name,
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(
                entry.sets.isEmpty
                    ? 'No sets'
                    : entry.sets
                          .map(
                            (x) => x.weightKg == 0
                                ? '${x.reps}'
                                : '${kg(x.weightKg)}×${x.reps}',
                          )
                          .join(', '),
              ),
              trailing: entry.difficulty == null
                  ? null
                  : Text(
                      entry.difficulty!.emoji,
                      style: const TextStyle(fontSize: 26),
                    ),
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.emoji, this.label, this.value);

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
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
