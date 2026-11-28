import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../data/food.dart';
import '../data/food_repository.dart';
import '../logic/food_day_cubit.dart';
import '../../scan/ui/meal_scan_page.dart';
import '../../scan/ui/scan_widgets.dart';
import 'food_sheets.dart';

class FoodLogPage extends StatelessWidget {
  const FoodLogPage({super.key});

  Future<void> _add(BuildContext context) {
    final cubit = context.read<FoodDayCubit>();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddFoodSheet(
        catalog: context.read<FoodRepository>().catalog(),
        meal: cubit.isToday ? Meal.forHour(DateTime.now().hour) : Meal.lunch,
        onSave: cubit.add,
        onScan: (meal) => _scan(context, meal),
      ),
    );
  }

  /// Photo of the plate → check what was found → logged, then reload.
  Future<void> _scan(BuildContext context, Meal meal) async {
    final cubit = context.read<FoodDayCubit>();
    final path = await pickScanPhoto(
      context,
      title: 'Snap your plate 📷',
      subtitle: 'From above, the whole plate in the frame.',
    );
    if (path == null || !context.mounted) return;
    final logged = await context.push<bool>(
      Routes.scanMeal,
      extra: MealScanArgs(photoPath: path, date: cubit.date, meal: meal),
    );
    if (logged ?? false) await cubit.load();
  }

  Future<void> _edit(BuildContext context, FoodEntry entry) {
    final cubit = context.read<FoodDayCubit>();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EditFoodSheet(
        entry: entry,
        onSave: (choice) => cubit.update(entry.id, choice),
        onDelete: () => cubit.delete(entry.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<FoodDayCubit>();

    return Scaffold(
      appBar: AppBar(title: const Text('Food log')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_food'),
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add food'),
      ),
      body: BlocBuilder<FoodDayCubit, Loadable<FoodDayLog>>(
        builder: (context, state) {
          final day = state.data;
          return RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous day',
                      onPressed: cubit.previousDay,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        cubit.isToday ? 'Today' : shortDate(cubit.date),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next day',
                      onPressed: cubit.isToday ? null : cubit.nextDay,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                if (day == null)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: state.error != null
                          ? Text(state.error!.message)
                          : const CircularProgressIndicator(),
                    ),
                  )
                else ...[
                  FoodSummaryCard(day: day),
                  const SizedBox(height: 8),
                  for (final meal in Meal.values)
                    _MealSection(
                      meal: meal,
                      entries: day.inMeal(meal),
                      onTap: (e) => _edit(context, e),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Calories as a ring, protein as a bar, against targets worked out in code.
class FoodSummaryCard extends StatelessWidget {
  const FoodSummaryCard({super.key, required this.day, this.compact = false});

  final FoodDayLog day;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = day.targets;
    final ratio = t == null || t.kcal == 0 ? 0.0 : day.kcal / t.kcal;
    final left = t == null ? null : t.kcal - day.kcal;
    final proteinRatio = t == null || t.proteinG == 0
        ? 0.0
        : day.proteinG / t.proteinG;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox.square(
                  dimension: compact ? 64 : 96,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: min(1, ratio),
                        strokeWidth: compact ? 8 : 11,
                        strokeCap: StrokeCap.round,
                        color: ratio > 1.05
                            ? Brand.sun
                            : theme.colorScheme.primary,
                        backgroundColor: theme.colorScheme.surfaceContainerHigh,
                      ),
                      Center(
                        child: Text(
                          compact
                              ? '${(ratio * 100).round()}%'
                              : thousands(day.kcal),
                          key: const Key('kcal_eaten'),
                          style: compact
                              ? theme.textTheme.titleSmall
                              : theme.textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        compact ? '🍽️  Food today' : 'kcal eaten',
                        style: theme.textTheme.titleMedium,
                      ),
                      if (t != null)
                        Text(
                          left! >= 0
                              ? '${thousands(day.kcal)} of ${thousands(t.kcal)} · ${thousands(left)} left'
                              : '${thousands(-left)} over. No drama, tomorrow is new.',
                          key: const Key('kcal_left'),
                          style: theme.textTheme.bodyMedium,
                        ),
                      const SizedBox(height: 10),
                      if (t != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: min(1, proteinRatio),
                            minHeight: 8,
                            color: proteinRatio >= 1
                                ? Brand.lime
                                : Brand.violetBright,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHigh,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '🍗 ${day.proteinG.round()} / ${t.proteinG} g protein',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  Chip(label: Text('🍚 ${day.carbsG.round()} g carbs')),
                  Chip(label: Text('🥑 ${day.fatG.round()} g fat')),
                ],
              ),
              if (t?.floored ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '🛡️ Your target is held at a safe minimum. Eating less than this costs muscle and energy.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Numbers are estimates. Tap any food to adjust it.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MealSection extends StatelessWidget {
  const _MealSection({
    required this.meal,
    required this.entries,
    required this.onTap,
  });

  final Meal meal;
  final List<FoodEntry> entries;
  final ValueChanged<FoodEntry> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kcal = entries.fold<int>(0, (sum, e) => sum + e.kcal);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${meal.emoji}  ${meal.label}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (entries.isNotEmpty)
                Text(
                  '${thousands(kcal)} kcal',
                  style: theme.textTheme.labelLarge,
                ),
            ],
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Nothing yet.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
          for (final e in entries)
            Card(
              margin: const EdgeInsets.only(top: 6),
              child: ListTile(
                onTap: () => onTap(e),
                title: Text(e.name),
                subtitle: Text(
                  '${servingsLabel(e.servings)} × · ${e.proteinG.round()} g protein',
                ),
                trailing: Text(
                  '${thousands(e.kcal)} kcal',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
