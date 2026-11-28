import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../workout/data/workout.dart';
import '../../workout/data/workout_repository.dart';
import '../../workout/ui/widgets/workout_report.dart';

class WorkoutDetailPage extends StatefulWidget {
  const WorkoutDetailPage({super.key, required this.workoutId});

  final int workoutId;

  @override
  State<WorkoutDetailPage> createState() => _WorkoutDetailPageState();
}

class _WorkoutDetailPageState extends State<WorkoutDetailPage> {
  late final Future<Workout> _workout = context
      .read<WorkoutRepository>()
      .detail(widget.workoutId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: FutureBuilder(
        future: _workout,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Couldn't load this workout."));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final w = snapshot.data!;
          final theme = Theme.of(context);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Text(shortDate(w.startedAt), style: theme.textTheme.labelLarge),
              Text(w.title, style: theme.textTheme.headlineMedium),
              Text(
                volumeComparison(w.summary.volumeKg),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 20),
              WorkoutReport(workout: w),
            ],
          );
        },
      ),
    );
  }
}
