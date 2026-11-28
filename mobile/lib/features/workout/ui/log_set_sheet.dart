import 'package:flutter/material.dart';

import '../../../core/format/format.dart';
import '../../../core/widgets/ruler_picker.dart';
import '../data/workout.dart';

class LoggedSet {
  const LoggedSet(this.weightKg, this.reps, this.isWarmup, this.restSeconds);
  final double weightKg;
  final int reps;
  final bool isWarmup;
  final int restSeconds;
}

/// Weight and reps by dragging, warm-up and rest by tapping. Prefilled with
/// the best guess, so most sets are logged with a single tap.
class LogSetSheet extends StatefulWidget {
  const LogSetSheet({
    super.key,
    required this.entry,
    this.suggestion,
    this.lastRest,
  });

  final WorkoutEntry entry;
  final Suggestion? suggestion;
  final int? lastRest;

  static const restOptions = [0, 60, 90, 120, 180];

  @override
  State<LogSetSheet> createState() => _LogSetSheetState();
}

class _LogSetSheetState extends State<LogSetSheet> {
  late double _weight;
  late int _reps;
  bool _warmup = false;
  late int _rest;

  @override
  void initState() {
    super.initState();
    // Best guess: this session's last set, else the advisor's suggestion,
    // else an empty bar (or bodyweight).
    final last = widget.entry.sets.lastOrNull;
    final suggestion = widget.suggestion;
    final bodyweight = widget.entry.exercise.isBodyweight;
    _weight = last?.weightKg ?? suggestion?.weightKg ?? (bodyweight ? 0 : 20);
    _reps = last?.reps ?? suggestion?.reps ?? 10;
    _rest = widget.lastRest ?? 90;
  }

  String _restLabel(int seconds) =>
      seconds == 0 ? 'No rest' : clock(Duration(seconds: seconds));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final setNumber = widget.entry.sets.length + 1;
    final suggestion = widget.suggestion;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Set $setNumber', style: theme.textTheme.headlineSmall),
            Text(
              widget.entry.exercise.name,
              style: theme.textTheme.titleMedium,
            ),
            if (suggestion != null) ...[
              const SizedBox(height: 8),
              Text(
                '🎯 Aim: ${kg(suggestion.weightKg)} × ${suggestion.reps}',
                style: theme.textTheme.bodyLarge,
              ),
            ],
            const SizedBox(height: 20),
            RulerPicker(
              key: const Key('weight_ruler'),
              min: 0,
              max: 300,
              step: 0.5,
              unit: 'kg',
              value: _weight,
              onChanged: (v) => setState(() => _weight = v),
            ),
            const SizedBox(height: 16),
            RulerPicker(
              key: const Key('reps_ruler'),
              min: 1,
              max: 50,
              step: 1,
              unit: 'reps',
              majorEvery: 5,
              value: _reps.toDouble(),
              onChanged: (v) => setState(() => _reps = v.round()),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: const Text('🔥 Warm-up set'),
                  selected: _warmup,
                  onSelected: (v) => setState(() => _warmup = v),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Rest after this set', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final seconds in LogSetSheet.restOptions)
                  ChoiceChip(
                    label: Text(_restLabel(seconds)),
                    selected: _rest == seconds,
                    onSelected: (_) => setState(() => _rest = seconds),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                LoggedSet(_weight, _reps, _warmup, _rest),
              ),
              child: const Text('Log set 💪'),
            ),
          ],
        ),
      ),
    );
  }
}
