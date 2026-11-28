import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../progress/data/progress.dart';
import '../../progress/data/progress_repository.dart';
import '../logic/calendar_cubit.dart';

const _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<CalendarCubit, CalendarState>(
          builder: (context, state) {
            final cubit = context.read<CalendarCubit>();
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Calendar',
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      IconButton(
                        key: const Key('calendar_export'),
                        tooltip: 'Add to my phone calendar',
                        icon: const Icon(Icons.event_available_rounded),
                        onPressed: () => _export(context),
                      ),
                      IconButton(
                        tooltip: 'All workouts',
                        icon: const Icon(Icons.list_alt_rounded),
                        onPressed: () => context.push(Routes.allWorkouts),
                      ),
                    ],
                  ),
                  Text(
                    'Lime days: you showed up. Ringed days: you planned to.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Previous month',
                                onPressed: cubit.previous,
                                icon: const Icon(Icons.chevron_left_rounded),
                              ),
                              Expanded(
                                child: Text(
                                  monthTitle(state.month),
                                  key: const Key('calendar_month'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleLarge,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Next month',
                                onPressed: cubit.next,
                                icon: const Icon(Icons.chevron_right_rounded),
                              ),
                            ],
                          ),
                          _MonthGrid(
                            state: state,
                            today: cubit.today,
                            onSelect: cubit.select,
                          ),
                          if (state.loading)
                            const LinearProgressIndicator(minHeight: 2),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (state.data != null) _MonthStats(month: state.data!),
                  const SizedBox(height: 12),
                  if (state.error != null && state.data == null)
                    Text(state.error!.message, textAlign: TextAlign.center)
                  else
                    _DayDetail(
                      date: state.selected,
                      day: state.selectedDay,
                      planned:
                          state.data?.trainingDays.contains(
                            state.selected.weekday,
                          ) ??
                          false,
                      past: state.selected.isBefore(cubit.today),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Subscribing (rather than exporting a file) means new workouts show up
  /// in the phone's calendar by themselves.
  Future<void> _export(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final url = await context
          .read<ProgressRepository>()
          .calendarSubscription();
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        builder: (context) => _ExportSheet(url: url),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

class _ExportSheet extends StatelessWidget {
  const _ExportSheet({required this.url});

  final Uri url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messenger = ScaffoldMessenger.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Gym days in your calendar 📆',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Your phone subscribes once, then keeps itself up to date: planned gym days, '
              'plus every workout you finish. Even your boss will know leg day is sacred.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.event_available_rounded),
              label: const Text('Subscribe'),
              onPressed: () async {
                final opened = await launchUrl(
                  url,
                  mode: LaunchMode.externalApplication,
                );
                if (!opened) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No calendar app wanted it. Copy the link instead.',
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy link'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: url.toString()));
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Copied. It\'s a secret key: share it only with your calendar 🤫',
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.state,
    required this.today,
    required this.onSelect,
  });

  final CalendarState state;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final month = state.month;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Blank cells before the 1st, so it lands under its weekday.
    final lead = month.weekday - 1;
    final cells = lead + daysInMonth;
    final planned = state.data?.trainingDays ?? const <int>[];

    return Column(
      children: [
        Row(
          children: [
            for (final l in _weekdayLetters)
              Expanded(
                child: Center(
                  child: Text(l, style: theme.textTheme.labelLarge),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 48,
          ),
          itemCount: (cells / 7).ceil() * 7,
          itemBuilder: (context, i) {
            final dayNumber = i - lead + 1;
            if (dayNumber < 1 || dayNumber > daysInMonth) {
              return const SizedBox.shrink();
            }
            final date = DateTime(month.year, month.month, dayNumber);
            final day = state.data?.days[date];
            final trained = day?.workouts.isNotEmpty ?? false;
            final isPlanned =
                planned.contains(date.weekday) && !date.isBefore(today);
            final selected = date == state.selected;

            return InkWell(
              key: Key('day_${isoDate(date)}'),
              customBorder: const CircleBorder(),
              onTap: () => onSelect(date),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? scheme.primary
                          : trained
                          ? Brand.lime
                          : null,
                      border: isPlanned && !trained && !selected
                          ? Border.all(
                              color: scheme.primary.withValues(alpha: 0.5),
                              width: 2,
                            )
                          : date == today && !selected
                          ? Border.all(color: scheme.primary, width: 2)
                          : null,
                    ),
                    child: Text(
                      day?.milestones.isNotEmpty ?? false ? '🏆' : '$dayNumber',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? Colors.white
                            : trained
                            ? Brand.ink
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  // A small dot for a weigh-in.
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: day?.weightKg != null
                          ? Brand.sun
                          : Colors.transparent,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _MonthStats extends StatelessWidget {
  const _MonthStats({required this.month});

  final CalendarMonth month;

  @override
  Widget build(BuildContext context) {
    final workouts = month.days.values.expand((d) => d.workouts).toList();
    final volume = workouts.fold<double>(0, (sum, w) => sum + w.volumeKg);
    final minutes =
        workouts.fold<int>(0, (sum, w) => sum + w.durationSeconds) ~/ 60;
    final trophies = month.days.values.expand((d) => d.milestones).length;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        Chip(
          label: Text(
            '🏋️ ${workouts.length} ${workouts.length == 1 ? 'workout' : 'workouts'}',
            key: const Key('month_workouts'),
          ),
        ),
        Chip(label: Text('⏱️ ${duration(minutes * 60)}')),
        Chip(label: Text('📦 ${thousands(volume)} kg')),
        if (trophies > 0) Chip(label: Text('🏆 $trophies')),
      ],
    );
  }
}

class _DayDetail extends StatelessWidget {
  const _DayDetail({
    required this.date,
    required this.day,
    required this.planned,
    required this.past,
  });

  final DateTime date;
  final CalendarDay? day;
  final bool planned;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = day;
    final empty =
        d == null ||
        (d.workouts.isEmpty &&
            d.weightKg == null &&
            d.steps == null &&
            d.milestones.isEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(shortDate(date), style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (empty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(switch ((planned, past)) {
                (true, true) =>
                  "A planned gym day with no workout. We won't tell anyone 🤫",
                (true, false) =>
                  'Gym day! The barbell is already warming up 🔥',
                _ => 'Rest day. Muscles grow on these 😴',
              }, style: theme.textTheme.bodyLarge),
            ),
          )
        else ...[
          for (final m in d.milestones)
            Card(
              color: Brand.lime.withValues(alpha: 0.6),
              child: ListTile(
                leading: const Text('🏆', style: TextStyle(fontSize: 26)),
                title: Text(m),
              ),
            ),
          for (final w in d.workouts)
            Card(
              child: ListTile(
                leading: const Text('🏋️', style: TextStyle(fontSize: 26)),
                title: Text(w.title),
                subtitle: Text(
                  '${duration(w.durationSeconds)} · ${w.sets} sets · ${thousands(w.volumeKg)} kg',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Routes.workout(w.id)),
              ),
            ),
          if (d.weightKg != null || d.steps != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    if (d.weightKg != null)
                      Expanded(
                        child: Text(
                          '⚖️  ${kg(d.weightKg!)}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    if (d.steps != null)
                      Expanded(
                        child: Text(
                          '👟  ${thousands(d.steps!)}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
