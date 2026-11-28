import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/format/format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/progress.dart';

/// The weight chart: daily weigh-ins as faint dots, the trend as a bold
/// line, the goal as a dashed one. The numbers under it come from the
/// server, which is where they're calculated.
class WeightCard extends StatelessWidget {
  const WeightCard({
    super.key,
    required this.history,
    required this.days,
    required this.onDays,
    required this.onLog,
  });

  final WeightHistory history;
  final int days;
  final ValueChanged<int> onDays;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = history.summary;
    final faded = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('⚖️  Weight', style: theme.textTheme.titleMedium),
                      Text(
                        s.trendKg == null ? '—' : kg(s.trendKg!),
                        key: const Key('weight_trend'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Text(
                        'trend, not today\'s scale mood',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: faded,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  // The theme makes buttons full width; in a row it can't be.
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                  onPressed: onLog,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Weigh in'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (s.changeKg != null)
                  Chip(label: Text('${signedKg(s.changeKg!)} since start')),
                if (s.toGoKg != null && s.pace != WeightPace.reached)
                  Chip(label: Text('🎯 ${kg(s.toGoKg!.abs())} to go')),
                if (s.weeklyRateKg != null)
                  Chip(label: Text('${signedKg(s.weeklyRateKg!)} / week')),
                if (s.projectedDate != null)
                  Chip(label: Text('🏁 ETA ${dayMonth(s.projectedDate!)}')),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: history.points.isEmpty
                  ? Center(
                      child: Text(
                        'No weigh-ins yet. The scale is shy too 🙈',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: faded,
                        ),
                      ),
                    )
                  : _Chart(points: history.points, target: s.targetKg),
            ),
            const SizedBox(height: 8),
            Center(
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 30, label: Text('30 d')),
                  ButtonSegment(value: 90, label: Text('90 d')),
                  ButtonSegment(value: 365, label: Text('1 yr')),
                ],
                selected: {days},
                onSelectionChanged: (v) => onDays(v.first),
              ),
            ),
            const SizedBox(height: 14),
            _PaceBanner(pace: s.pace),
          ],
        ),
      ),
    );
  }
}

class _PaceBanner extends StatelessWidget {
  const _PaceBanner({required this.pace});

  final WeightPace pace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final warn = pace == WeightPace.tooFast;
    return Container(
      key: const Key('weight_pace'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warn
            ? Brand.sun.withValues(alpha: 0.35)
            : Brand.lime.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Text(pace.emoji, style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pace.title, style: theme.textTheme.titleSmall),
                Text(pace.tip, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({required this.points, this.target});

  final List<WeightPoint> points;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = points.first.date;
    double x(DateTime d) => d.difference(first).inHours / 24;

    final values = [
      for (final p in points) ...[p.weightKg, p.trendKg],
      ?target,
    ];
    final minY = (values.reduce(min) - 1).floorToDouble();
    final maxY = (values.reduce(max) + 1).ceilToDouble();
    final span = max(x(points.last.date), 1.0);

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        minX: 0,
        maxX: span,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: max(1, ((maxY - minY) / 3).roundToDouble()),
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  v.round().toString(),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: max(1, span / 3),
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  dayMonth(first.add(Duration(days: v.round()))),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (target != null)
              HorizontalLine(
                y: target!,
                color: Brand.sun,
                strokeWidth: 2,
                dashArray: [6, 5],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Brand.ink,
                    fontSize: 11,
                  ),
                  labelResolver: (_) => '🎯 ${kg(target!)}',
                ),
              ),
          ],
        ),
        lineBarsData: [
          // Each weigh-in: dots only, faint.
          LineChartBarData(
            spots: [for (final p in points) FlSpot(x(p.date), p.weightKg)],
            barWidth: 0,
            color: Colors.transparent,
            dotData: FlDotData(
              getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                radius: 3,
                color: scheme.primary.withValues(alpha: 0.3),
                strokeWidth: 0,
              ),
            ),
          ),
          // The trend.
          LineChartBarData(
            spots: [for (final p in points) FlSpot(x(p.date), p.trendKg)],
            isCurved: true,
            preventCurveOverShooting: true,
            barWidth: 4,
            color: scheme.primary,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  scheme.primary.withValues(alpha: 0.18),
                  scheme.primary.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
