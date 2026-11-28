import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../food/data/food.dart';
import '../../food/ui/food_sheets.dart';
import '../logic/meal_scan_cubit.dart';
import 'scan_widgets.dart';

/// What the meal-scan route needs: the photo and where the food goes.
class MealScanArgs {
  const MealScanArgs({
    required this.photoPath,
    required this.date,
    required this.meal,
  });

  final String photoPath;
  final DateTime date;
  final Meal meal;
}

const _lookingLines = [
  'Counting the injera layers… 🫓',
  'Estimating the niter kibbeh (generously)…',
  'Measuring portions by eye, like your mum does…',
  'Resisting the urge to take a bite…',
];

/// Snap a plate, check what the AI found, log it. Pops true once logged.
class MealScanPage extends StatelessWidget {
  const MealScanPage({super.key});

  Future<void> _newPhoto(BuildContext context) async {
    final cubit = context.read<MealScanCubit>();
    final path = await pickScanPhoto(
      context,
      title: 'Snap your plate 📷',
      subtitle: 'From above, the whole plate in the frame.',
    );
    if (path != null && context.mounted) {
      context.pushReplacement(
        Routes.scanMeal,
        extra: MealScanArgs(
          photoPath: path,
          date: cubit.date,
          meal: cubit.state.meal,
        ),
      );
    }
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<MealScanCubit>();
    final error = await cubit.save();
    if (!context.mounted) return;
    if (error == null) {
      context.pop(true);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MealScanCubit>();
    return BlocBuilder<MealScanCubit, MealScanState>(
      builder: (context, state) {
        final scan = state.scan.data;
        final ready = scan != null && scan.isFood && !state.scan.loading;
        return Scaffold(
          appBar: AppBar(title: const Text("What's on the plate?")),
          bottomNavigationBar: ready
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: FilledButton(
                      key: const Key('log_scanned_meal'),
                      onPressed: state.saving || state.chosen.isEmpty
                          ? null
                          : () => _save(context),
                      child: state.saving
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            )
                          : Text(
                              'Log ${state.chosen.length} '
                              '${state.chosen.length == 1 ? 'food' : 'foods'} '
                              'to ${state.meal.label.toLowerCase()} 🍽️',
                            ),
                    ),
                  ),
                )
              : null,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              ScanPhoto(path: cubit.photoPath, height: ready ? 150 : 220),
              if (state.scan.loading)
                const ScanLoading(lines: _lookingLines)
              else if (state.scan.error != null)
                ScanErrorView(
                  error: state.scan.error!,
                  onRetry: cubit.scan,
                  onNewPhoto: () => _newPhoto(context),
                )
              else if (scan != null && !scan.isFood)
                _NoFood(onNewPhoto: () => _newPhoto(context))
              else if (ready)
                _Found(state: state, isDemo: scan.isDemo),
            ],
          ),
        );
      },
    );
  }
}

class _NoFood extends StatelessWidget {
  const _NoFood({required this.onNewPhoto});

  final VoidCallback onNewPhoto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '🐐',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 52),
        ),
        Text(
          "That doesn't look like food. Unless you're a goat.",
          key: const Key('no_food'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onNewPhoto,
          child: const Text('Try another photo'),
        ),
      ],
    ),
  );
}

class _Found extends StatelessWidget {
  const _Found({required this.state, required this.isDemo});

  final MealScanState state;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<MealScanCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Found ${state.drafts.length} '
                '${state.drafts.length == 1 ? 'thing' : 'things'}',
                style: theme.textTheme.titleLarge,
              ),
            ),
            ConfidenceChip(confidence: state.scan.data!.confidence),
          ],
        ),
        if (isDemo) ...[const SizedBox(height: 8), const DemoBadge()],
        const SizedBox(height: 12),
        MealChips(value: state.meal, onChanged: cubit.setMeal),
        const SizedBox(height: 8),
        for (final (i, d) in state.drafts.indexed)
          _DraftCard(
            draft: d,
            onToggle: () => cubit.toggle(i),
            onServings: (v) => cubit.setServings(i, v),
          ),
        const SizedBox(height: 12),
        Text(
          '≈ ${thousands(state.kcal)} kcal · ${state.proteinG.round()} g protein',
          key: const Key('scan_total'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Untick anything that isn\'t yours, fix the portions, then log it. '
          'You can still change everything in the food log.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// One found food: tick it in or out, nudge the portion in quarters.
class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.draft,
    required this.onToggle,
    required this.onServings,
  });

  final MealDraft draft;
  final VoidCallback onToggle;
  final ValueChanged<double> onServings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = draft.item;
    final n = draft.nutrition;
    return Opacity(
      opacity: draft.included ? 1 : 0.45,
      child: Card(
        key: Key('draft_${item.name}'),
        margin: const EdgeInsets.only(top: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Row(
            children: [
              Checkbox(value: draft.included, onChanged: (_) => onToggle()),
              Text(item.emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall),
                    Text(
                      item.fromCatalog
                          ? '${thousands(n.kcal)} kcal · ${n.proteinG.round()} g protein'
                          : '${thousands(n.kcal)} kcal · AI guess 🤖',
                      key: Key('draft_kcal_${item.name}'),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (item.fromCatalog)
                      Text(
                        '1 = ${item.serving}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.55,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _Stepper(
                name: item.name,
                value: draft.servings,
                enabled: draft.included,
                onChanged: onServings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.name,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String name;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Brand.lime.withValues(alpha: enabled ? 0.35 : 0.15),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: Key('less_$name'),
          visualDensity: VisualDensity.compact,
          onPressed: enabled && value > 0.25
              ? () => onChanged(value - 0.25)
              : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        Text(
          '${servingsLabel(value)}×',
          key: Key('servings_$name'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        IconButton(
          key: Key('more_$name'),
          visualDensity: VisualDensity.compact,
          onPressed: enabled && value < 5
              ? () => onChanged(value + 0.25)
              : null,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    ),
  );
}
