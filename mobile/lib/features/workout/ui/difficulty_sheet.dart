import 'package:flutter/material.dart';

import '../../../core/widgets/choice_card.dart';
import '../data/workout.dart';

/// "How did it feel?" Four cards, one tap.
class DifficultySheet extends StatelessWidget {
  const DifficultySheet({super.key, required this.exerciseName});

  final String exerciseName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'How did $exerciseName feel?',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Be honest. This sets your weights next time.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 16),
            for (final d in Difficulty.values)
              ChoiceCard(
                emoji: d.emoji,
                title: d.label,
                subtitle: d.tagline,
                selected: false,
                onTap: () => Navigator.pop(context, d),
              ),
          ],
        ),
      ),
    );
  }
}
