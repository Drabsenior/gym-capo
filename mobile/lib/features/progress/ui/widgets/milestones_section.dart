import 'package:flutter/material.dart';

import '../../../../core/format/format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/progress.dart';

class MilestonesSection extends StatelessWidget {
  const MilestonesSection({
    super.key,
    required this.milestones,
    required this.onNew,
    required this.onDelete,
  });

  final List<Milestone> milestones;
  final VoidCallback onNew;
  final ValueChanged<Milestone> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = milestones.where((m) => !m.achieved).toList();
    final done = milestones.where((m) => m.achieved).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('🏆  Milestones', style: theme.textTheme.titleLarge),
            ),
            TextButton.icon(
              onPressed: onNew,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New'),
            ),
          ],
        ),
        if (milestones.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No milestones yet. Set one. Future you loves a party 🎉',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ),
        for (final m in open)
          Dismissible(
            key: ValueKey('milestone_${m.id}'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              child: const Icon(Icons.delete_outline_rounded),
            ),
            onDismissed: (_) => onDelete(m),
            child: _OpenMilestone(milestone: m),
          ),
        if (done.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Trophy shelf', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in done)
                Chip(
                  avatar: const Text('🏆'),
                  backgroundColor: Brand.lime.withValues(alpha: 0.5),
                  label: Text('${m.title} · ${dayMonth(m.achievedAt!)}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _OpenMilestone extends StatelessWidget {
  const _OpenMilestone({required this.milestone});

  final Milestone milestone;

  String _current(Milestone m) {
    final now = m.current;
    if (now == null) return '';
    return switch (m.type) {
      MilestoneType.bodyWeight || MilestoneType.lift => 'Now ${kg(now)}',
      MilestoneType.workouts => '${now.round()} done',
      MilestoneType.stepDay => 'Best ${thousands(now)}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = milestone;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Text(m.type.emoji, style: const TextStyle(fontSize: 30)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: m.percent / 100,
                      minHeight: 10,
                      color: m.percent >= 90
                          ? Brand.lime
                          : theme.colorScheme.primary,
                      backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${m.percent}%  ·  ${_current(m)}${m.percent >= 90 ? '  · so close! 🤏' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
