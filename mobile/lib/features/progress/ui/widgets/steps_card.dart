import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/format/format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/progress.dart';

const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

class StepsCard extends StatelessWidget {
  const StepsCard({
    super.key,
    required this.history,
    required this.onAdd,
    required this.onGoal,
    this.syncButton,
  });

  final StepHistory history;
  final VoidCallback onAdd;
  final VoidCallback onGoal;

  /// "Sync Apple Health". Sits in a Row: it brings its own Expanded, or
  /// nothing at all on phones without a health app.
  final Widget? syncButton;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = history.summary;
    final faded = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final ratio = s.goal == 0 ? 0.0 : min(1.0, s.today / s.goal);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                        '👟  Steps today',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        thousands(s.today),
                        key: const Key('steps_today'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      InkWell(
                        key: const Key('step_goal'),
                        onTap: onGoal,
                        borderRadius: BorderRadius.circular(8),
                        child: Text(
                          'of ${thousands(s.goal)} ✏️',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: faded,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: 72,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: ratio,
                        strokeWidth: 9,
                        strokeCap: StrokeCap.round,
                        color: ratio >= 1
                            ? Brand.lime
                            : theme.colorScheme.primary,
                        backgroundColor: theme.colorScheme.surfaceContainerHigh,
                      ),
                      Center(
                        child: Text(
                          ratio >= 1 ? '🎉' : '${(ratio * 100).round()}%',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text(
                    s.streak == 0
                        ? '🧊 No streak yet'
                        : '🔥 ${s.streak}-day streak',
                  ),
                ),
                Chip(label: Text('📊 avg ${thousands(s.average)}')),
                if (s.bestSteps != null)
                  Chip(label: Text('🏅 best ${thousands(s.bestSteps!)}')),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 150,
              child: _Bars(days: history.days, goal: s.goal),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Add steps'),
                  ),
                ),
                ?syncButton,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.days, required this.goal});

  final List<StepDay> days;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final top = [goal, for (final d in days) d.steps ?? 0].reduce(max) * 1.15;

    return BarChart(
      BarChartData(
        maxY: top.toDouble(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  _letters[days[v.toInt()].date.weekday - 1],
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: goal.toDouble(),
              color: Brand.sun,
              strokeWidth: 2,
              dashArray: [6, 5],
            ),
          ],
        ),
        barGroups: [
          for (var i = 0; i < days.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: (days[i].steps ?? 0).toDouble(),
                  width: 12,
                  borderRadius: BorderRadius.circular(6),
                  color: (days[i].steps ?? 0) >= goal
                      ? Brand.lime
                      : scheme.primary.withValues(alpha: 0.55),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
