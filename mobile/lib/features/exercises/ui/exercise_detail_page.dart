import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/routing/app_router.dart';
import '../../workout/data/workout.dart';
import '../data/exercise.dart';
import '../data/exercise_repository.dart';
import 'exercise_thumb.dart';

class ExerciseDetailPage extends StatefulWidget {
  const ExerciseDetailPage({super.key, required this.exerciseId});

  final int exerciseId;

  @override
  State<ExerciseDetailPage> createState() => _ExerciseDetailPageState();
}

class _ExerciseDetailPageState extends State<ExerciseDetailPage> {
  // Read-only and one-shot, so a FutureBuilder is enough here; a Cubit pays
  // off when a screen has actions that change its state.
  late final Future<(Exercise, Suggestion?)> _data;

  @override
  void initState() {
    super.initState();
    final repo = context.read<ExerciseRepository>();
    _data = (
      repo.detail(widget.exerciseId),
      repo.suggestion(widget.exerciseId),
    ).wait;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Couldn't load this exercise."));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (exercise, suggestion) = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Center(child: ExerciseThumb(exercise: exercise, size: 160)),
              const SizedBox(height: 16),
              Text(exercise.name, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text('${exercise.emoji} ${exercise.category}')),
                  for (final e in exercise.equipment) Chip(label: Text(e)),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('form_check'),
                onPressed: () =>
                    context.push(Routes.formCheck, extra: exercise),
                icon: const Icon(Icons.videocam_rounded),
                label: const Text('Check my form'),
              ),
              if (suggestion != null) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Last time (${shortDate(suggestion.lastDate)}): '
                      '${suggestion.lastSets.map((x) => '${kg(x.$1)}×${x.$2}').join(', ')}\n'
                      '🎯 Next: ${kg(suggestion.weightKg)} × ${suggestion.reps}',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ),
              ],
              if (exercise.primaryMuscles.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Works', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in exercise.primaryMuscles)
                      Chip(
                        label: Text(m),
                        backgroundColor: theme.colorScheme.secondary,
                        labelStyle: TextStyle(
                          color: theme.colorScheme.onSecondary,
                        ),
                      ),
                    for (final m in exercise.secondaryMuscles)
                      Chip(label: Text(m)),
                  ],
                ),
              ],
              if (exercise.description != null) ...[
                const SizedBox(height: 20),
                Text('How to', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(exercise.description!, style: theme.textTheme.bodyLarge),
              ],
              if (exercise.attribution != null) ...[
                const SizedBox(height: 24),
                Text(exercise.attribution!, style: theme.textTheme.bodySmall),
              ],
            ],
          );
        },
      ),
    );
  }
}
