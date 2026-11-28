import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/widgets/choice_card.dart';
import '../../../core/widgets/ruler_picker.dart';
import '../../exercises/data/exercise.dart';
import '../data/progress.dart';

/// Saves and returns an error message, or null when it worked.
typedef Submit = Future<String?> Function();

/// Every sheet here ends the same way: a button that saves, shows a spinner
/// while it does, and either closes the sheet or shows why it couldn't.
class _SheetFrame extends StatefulWidget {
  const _SheetFrame({
    required this.title,
    required this.subtitle,
    required this.children,
    required this.buttonLabel,
    required this.onSubmit,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final String buttonLabel;

  /// null disables the button (something still needs choosing).
  final Submit? onSubmit;

  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> {
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSubmit!();
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.headlineSmall),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 20),
            ...widget.children,
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('sheet_error'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving || widget.onSubmit == null ? null : _submit,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : Text(widget.buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Today, yesterday, or the day before: most people log late, not early.
class _DayChips extends StatelessWidget {
  const _DayChips({
    required this.today,
    required this.value,
    required this.onChanged,
  });

  final DateTime today;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (var i = 0; i < 3; i++) today.subtract(Duration(days: i)),
    ];
    String label(int i) => switch (i) {
      0 => 'Today',
      1 => 'Yesterday',
      _ => shortDate(days[i]),
    };
    return Wrap(
      spacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < days.length; i++)
          ChoiceChip(
            label: Text(label(i)),
            selected: value == days[i],
            onSelected: (_) => onChanged(days[i]),
          ),
      ],
    );
  }
}

String _stepsLabel(double v) =>
    v >= 1000 ? '${(v / 1000).round()}k' : v.round().toString();

class LogWeightSheet extends StatefulWidget {
  const LogWeightSheet({
    super.key,
    required this.startKg,
    required this.onSave,
    this.today,
  });

  final double startKg;
  final DateTime? today;
  final Future<String?> Function(DateTime day, double kg) onSave;

  @override
  State<LogWeightSheet> createState() => _LogWeightSheetState();
}

class _LogWeightSheetState extends State<LogWeightSheet> {
  late final DateTime _today = dateOnly(widget.today ?? DateTime.now());
  late DateTime _day = _today;
  late double _kg = widget.startKg;

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Step on the scale ⚖️',
      subtitle:
          'Same time each day works best. Morning, after the bathroom, before breakfast.',
      buttonLabel: 'Save weigh-in',
      onSubmit: () => widget.onSave(_day, _kg),
      children: [
        _DayChips(
          today: _today,
          value: _day,
          onChanged: (d) => setState(() => _day = d),
        ),
        const SizedBox(height: 16),
        RulerPicker(
          key: const Key('weight_log_ruler'),
          min: 30,
          max: 200,
          step: 0.1,
          unit: 'kg',
          value: _kg,
          onChanged: (v) => _kg = v,
        ),
      ],
    );
  }
}

class LogStepsSheet extends StatefulWidget {
  const LogStepsSheet({
    super.key,
    required this.initial,
    required this.onSave,
    this.today,
  });

  final int initial;
  final DateTime? today;
  final Future<String?> Function(DateTime day, int steps) onSave;

  @override
  State<LogStepsSheet> createState() => _LogStepsSheetState();
}

class _LogStepsSheetState extends State<LogStepsSheet> {
  late final DateTime _today = dateOnly(widget.today ?? DateTime.now());
  late DateTime _day = _today;
  late double _steps = widget.initial.toDouble();

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Add steps 👟',
      subtitle: 'From your watch, your phone, or your honest estimate.',
      buttonLabel: 'Save steps',
      onSubmit: () => widget.onSave(_day, _steps.round()),
      children: [
        _DayChips(
          today: _today,
          value: _day,
          onChanged: (d) => setState(() => _day = d),
        ),
        const SizedBox(height: 16),
        RulerPicker(
          key: const Key('steps_ruler'),
          min: 0,
          max: 40000,
          step: 100,
          unit: 'steps',
          value: _steps,
          format: thousands,
          tickLabel: _stepsLabel,
          onChanged: (v) => _steps = v,
        ),
      ],
    );
  }
}

class StepGoalSheet extends StatefulWidget {
  const StepGoalSheet({super.key, required this.goal, required this.onSave});

  final int goal;
  final Future<String?> Function(int goal) onSave;

  @override
  State<StepGoalSheet> createState() => _StepGoalSheetState();
}

class _StepGoalSheetState extends State<StepGoalSheet> {
  late double _goal = widget.goal.toDouble();

  String get _quip => switch (_goal) {
    < 5000 => 'A gentle start. Every step counts.',
    < 8000 => 'Solid. Your couch will miss you a little.',
    < 12000 => 'The sweet spot. Doctors nod approvingly.',
    _ => 'Are you training for Abebe Bikila\'s record? 🏃',
  };

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Daily step goal 🎯',
      subtitle: _quip,
      buttonLabel: 'Set goal',
      onSubmit: () => widget.onSave(_goal.round()),
      children: [
        RulerPicker(
          key: const Key('step_goal_ruler'),
          min: 1000,
          max: 30000,
          step: 500,
          unit: 'steps',
          majorEvery: 4,
          value: _goal,
          format: thousands,
          tickLabel: _stepsLabel,
          onChanged: (v) => setState(() => _goal = v),
        ),
      ],
    );
  }
}

/// Pick a kind of milestone, then drag to the target.
class NewMilestoneSheet extends StatefulWidget {
  const NewMilestoneSheet({
    super.key,
    required this.onSave,
    this.currentKg,
    this.targetKg,
  });

  final double? currentKg;
  final double? targetKg;
  final Future<String?> Function(
    MilestoneType type,
    double target,
    int? exerciseId,
  )
  onSave;

  @override
  State<NewMilestoneSheet> createState() => _NewMilestoneSheetState();
}

class _NewMilestoneSheetState extends State<NewMilestoneSheet> {
  MilestoneType? _type;
  Exercise? _exercise;
  double _target = 0;

  void _choose(MilestoneType type) {
    setState(() {
      _type = type;
      _target = switch (type) {
        MilestoneType.bodyWeight =>
          widget.targetKg ?? ((widget.currentKg ?? 75) - 2).roundToDouble(),
        MilestoneType.lift => 60,
        MilestoneType.workouts => 25,
        MilestoneType.stepDay => 15000,
      };
    });
  }

  Future<void> _pickExercise() async {
    final picked = await context.push<Exercise>(Routes.pickExercise);
    if (picked != null && mounted) setState(() => _exercise = picked);
  }

  @override
  Widget build(BuildContext context) {
    final type = _type;
    if (type == null) {
      return _SheetFrame(
        title: 'New milestone 🏆',
        subtitle: 'Pick something worth a little party.',
        buttonLabel: 'Next',
        onSubmit: null,
        children: [
          for (final t in MilestoneType.values)
            ChoiceCard(
              emoji: t.emoji,
              title: t.label,
              subtitle: t.blurb,
              selected: false,
              onTap: () => _choose(t),
            ),
        ],
      );
    }

    final needsExercise = type == MilestoneType.lift && _exercise == null;
    return _SheetFrame(
      title: '${type.emoji} ${type.label}',
      subtitle: switch (type) {
        MilestoneType.bodyWeight => 'Where do you want the scale to say?',
        MilestoneType.lift => 'Heaviest working set counts. Warm-ups don\'t.',
        MilestoneType.workouts => 'Finished workouts, all time.',
        MilestoneType.stepDay => 'In a single day. Weddings count.',
      },
      buttonLabel: 'Set milestone 🎯',
      onSubmit: needsExercise
          ? null
          : () => widget.onSave(type, _target, _exercise?.id),
      children: [
        if (type == MilestoneType.lift) ...[
          OutlinedButton.icon(
            onPressed: _pickExercise,
            icon: const Icon(Icons.search_rounded),
            label: Text(_exercise?.name ?? 'Choose an exercise'),
          ),
          const SizedBox(height: 16),
        ],
        switch (type) {
          MilestoneType.bodyWeight => RulerPicker(
            key: const Key('milestone_ruler'),
            min: 30,
            max: 200,
            step: 0.5,
            unit: 'kg',
            value: _target,
            onChanged: (v) => _target = v,
          ),
          MilestoneType.lift => RulerPicker(
            key: const Key('milestone_ruler'),
            min: 2.5,
            max: 300,
            step: 2.5,
            unit: 'kg',
            majorEvery: 4,
            value: _target,
            onChanged: (v) => _target = v,
          ),
          MilestoneType.workouts => RulerPicker(
            key: const Key('milestone_ruler'),
            min: 1,
            max: 500,
            step: 1,
            unit: 'workouts',
            value: _target,
            onChanged: (v) => _target = v,
          ),
          MilestoneType.stepDay => RulerPicker(
            key: const Key('milestone_ruler'),
            min: 1000,
            max: 50000,
            step: 500,
            unit: 'steps',
            majorEvery: 4,
            value: _target,
            format: thousands,
            tickLabel: _stepsLabel,
            onChanged: (v) => _target = v,
          ),
        },
        TextButton(
          onPressed: () => setState(() => _type = null),
          child: const Text('← Pick a different kind'),
        ),
      ],
    );
  }
}
