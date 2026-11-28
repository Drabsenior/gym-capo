import 'package:flutter/material.dart';

import '../../exercises/data/exercise.dart';
import '../../exercises/ui/exercise_thumb.dart';

class ExerciseSetup {
  const ExerciseSetup({this.variation, this.equipmentNote});
  final String? variation;
  final String? equipmentNote;
}

/// Which variation and which machine, both optional, before adding the
/// exercise to the workout.
class AddExerciseSheet extends StatefulWidget {
  const AddExerciseSheet({super.key, required this.exercise});

  final Exercise exercise;

  static const variations = [
    'Wide grip',
    'Close grip',
    'Incline',
    'Decline',
    'Single arm',
    'Seated',
    'Standing',
    'Paused',
  ];

  @override
  State<AddExerciseSheet> createState() => _AddExerciseSheetState();
}

class _AddExerciseSheetState extends State<AddExerciseSheet> {
  String? _variation;
  final _machine = TextEditingController();

  @override
  void dispose() {
    _machine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Keeps the text field above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ExerciseThumb(exercise: widget.exercise, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.exercise.name,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Variation (optional)', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final v in AddExerciseSheet.variations)
                    ChoiceChip(
                      label: Text(v),
                      selected: _variation == v,
                      onSelected: (on) =>
                          setState(() => _variation = on ? v : null),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Machine or station (optional)',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _machine,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'e.g. Hammer Strength #3, the squeaky one',
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  ExerciseSetup(
                    variation: _variation,
                    equipmentNote: _machine.text.trim().isEmpty
                        ? null
                        : _machine.text.trim(),
                  ),
                ),
                child: const Text('Add to workout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
