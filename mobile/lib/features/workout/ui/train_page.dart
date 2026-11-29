import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/state/loadable.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../exercises/data/exercise.dart';
import '../../routines/data/routine.dart';
import '../../routines/logic/routines_cubit.dart';
import '../../routines/data/link.dart';
import '../../scan/ui/scan_widgets.dart';
import '../data/workout.dart';
import '../logic/active_workout_cubit.dart';
import '../logic/rest_timer_cubit.dart';
import 'add_exercise_sheet.dart';
import 'difficulty_sheet.dart';
import 'log_set_sheet.dart';
import 'widgets/elapsed_label.dart';
import 'widgets/exercise_card.dart';
import 'widgets/workout_report.dart';

/// The Train tab: start a workout, log it live, then see the summary.
class TrainPage extends StatelessWidget {
  const TrainPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ActiveWorkoutCubit, ActiveWorkoutState>(
      listenWhen: (a, b) =>
          (b is WorkoutRunning && b.error != null) ||
          (b is WorkoutIdle && b.error != null),
      listener: (context, state) {
        final message = switch (state) {
          WorkoutRunning(:final error) => error,
          WorkoutIdle(:final error) => error,
          _ => null,
        };
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
        context.read<ActiveWorkoutCubit>().clearError();
      },
      builder: (context, state) => Scaffold(
        body: SafeArea(
          child: switch (state) {
            WorkoutLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            WorkoutIdle() => const _StartView(),
            WorkoutRunning() => _LiveView(state: state),
            WorkoutFinished(:final workout) => _SummaryView(workout: workout),
          },
        ),
      ),
    );
  }
}

class _StartView extends StatefulWidget {
  const _StartView();

  @override
  State<_StartView> createState() => _StartViewState();
}

class _StartViewState extends State<_StartView> {
  bool _starting = false;

  Future<void> _scanMachine(BuildContext context) async {
    final path = await pickScanPhoto(
      context,
      title: "What's this machine? 📷",
      subtitle: "Snap it and we'll tell you what it is and how to use it.",
    );
    if (path != null && context.mounted) {
      context.push(Routes.scanEquipment, extra: path);
    }
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    await context.read<ActiveWorkoutCubit>().start();
    if (mounted) setState(() => _starting = false);
  }

  Future<void> _importFromClipboard(BuildContext context) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!context.mounted) return;
    if (!isWorkoutLink(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No TikTok, YouTube or Instagram link on your clipboard.',
          ),
        ),
      );
      return;
    }
    await _openImport(context, text);
  }

  Future<void> _openImport(BuildContext context, [String? url]) async {
    final routines = context.read<RoutinesCubit>();
    await context.push<bool>(Routes.importWorkout, extra: url);
    await routines.load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 140,
            height: 140,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Brand.lime,
              shape: BoxShape.circle,
            ),
            child: const Text('🏋️', style: TextStyle(fontSize: 70)),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Ready to lift?',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Your muscles called. They want attention.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: _starting ? null : _start,
          child: const Text('Start workout'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.push(Routes.library),
          icon: const Icon(Icons.menu_book_rounded),
          label: const Text('Browse exercises'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('scan_machine'),
          onPressed: () => _scanMachine(context),
          icon: const Icon(Icons.photo_camera_rounded),
          label: const Text("What's this machine?"),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('import_workout'),
          onPressed: () => _openImport(context),
          icon: const Icon(Icons.video_library_rounded),
          label: const Text('Import a workout video'),
        ),
        // Shown when there's text on the clipboard. Reading it waits for a
        // tap, so iOS doesn't ask "allow paste?" out of nowhere.
        FutureBuilder<bool>(
          future: Clipboard.hasStrings(),
          builder: (context, snapshot) => snapshot.data ?? false
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    color: Brand.lime.withValues(alpha: 0.35),
                    child: ListTile(
                      key: const Key('clipboard_import'),
                      leading: const Text('📋', style: TextStyle(fontSize: 26)),
                      title: const Text('Copied a workout link?'),
                      subtitle: const Text('Tap to turn it into a routine'),
                      onTap: () => _importFromClipboard(context),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const _RoutineList(),
      ],
    );
  }
}

/// Saved routines, each one tap from a workout.
class _RoutineList extends StatelessWidget {
  const _RoutineList();

  Future<void> _start(BuildContext context, Routine routine) async {
    final workout = context.read<ActiveWorkoutCubit>();
    final error = await context.read<RoutinesCubit>().start(routine.id);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    await workout.load();
  }

  Future<void> _delete(BuildContext context, Routine routine) async {
    final cubit = context.read<RoutinesCubit>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${routine.name}"?'),
        content: const Text(
          'Workouts you already did with it stay in your history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure ?? false) await cubit.delete(routine.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<RoutinesCubit, Loadable<List<Routine>>>(
      builder: (context, state) {
        final routines = state.data ?? const <Routine>[];
        if (routines.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 28),
            Text('Your routines', style: theme.textTheme.titleLarge),
            for (final r in routines)
              Card(
                key: Key('routine_${r.id}'),
                margin: const EdgeInsets.only(top: 10),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      Text(
                        r.source.emoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.name, style: theme.textTheme.titleMedium),
                            Text(
                              r.exercises
                                      .map((e) => e.exercise.name)
                                      .take(3)
                                      .join(' · ') +
                                  (r.exercises.length > 3
                                      ? ' +${r.exercises.length - 3}'
                                      : ''),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Routine options',
                        onSelected: (_) => _delete(context, r),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                      FilledButton(
                        key: Key('start_routine_${r.id}'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: () => _start(context, r),
                        child: const Text('Start'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LiveView extends StatelessWidget {
  const _LiveView({required this.state});

  final WorkoutRunning state;

  Future<void> _addExercise(BuildContext context) async {
    final cubit = context.read<ActiveWorkoutCubit>();
    final exercise = await context.push<Exercise>(Routes.pickExercise);
    if (exercise == null || !context.mounted) return;
    final setup = await showModalBottomSheet<ExerciseSetup>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddExerciseSheet(exercise: exercise),
    );
    if (setup == null) return;
    await cubit.addExercise(
      exercise,
      equipmentNote: setup.equipmentNote,
      variation: setup.variation,
    );
  }

  Future<void> _logSet(BuildContext context, WorkoutEntry entry) async {
    final cubit = context.read<ActiveWorkoutCubit>();
    final rest = context.read<RestTimerCubit>();
    // Reuse whatever rest the user picked last in this workout.
    final lastRest = state.workout.entries
        .expand((e) => e.sets)
        .map((s) => s.restSeconds)
        .nonNulls
        .lastOrNull;

    final logged = await showModalBottomSheet<LoggedSet>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LogSetSheet(
        entry: entry,
        suggestion: state.suggestions[entry.exercise.id],
        lastRest: lastRest,
      ),
    );
    if (logged == null) return;

    final saved = await cubit.logSet(
      entry,
      weightKg: logged.weightKg,
      reps: logged.reps,
      isWarmup: logged.isWarmup,
      restSeconds: logged.restSeconds,
    );
    if (saved && logged.restSeconds > 0) {
      rest.start(Duration(seconds: logged.restSeconds));
    }
  }

  Future<void> _rate(BuildContext context, WorkoutEntry entry) async {
    final cubit = context.read<ActiveWorkoutCubit>();
    final difficulty = await showModalBottomSheet<Difficulty>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DifficultySheet(exerciseName: entry.exercise.name),
    );
    if (difficulty != null) await cubit.rate(entry, difficulty);
  }

  Future<void> _discard(BuildContext context) async {
    final cubit = context.read<ActiveWorkoutCubit>();
    final rest = context.read<RestTimerCubit>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this workout?'),
        content: const Text(
          "Everything you logged in it will be gone. Like it never happened. (We won't tell.)",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (sure == true) {
      rest.skip();
      await cubit.discard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final workout = state.workout;
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: Brand.heroGradient,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'WORKOUT IN PROGRESS',
                      style: text.labelLarge?.copyWith(
                        color: Colors.white70,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Workout options',
                    iconColor: Colors.white,
                    onSelected: (_) => _discard(context),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'discard',
                        child: Text('Discard workout'),
                      ),
                    ],
                  ),
                ],
              ),
              ElapsedLabel(
                since: workout.startedAt,
                style: text.displaySmall?.copyWith(color: Colors.white),
              ),
              Text(
                '${workout.loggedSets} sets · ${workout.entries.length} exercises',
                style: text.bodyLarge?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.lime,
                  foregroundColor: Brand.ink,
                ),
                onPressed: state.busy
                    ? null
                    : () {
                        if (workout.loggedSets == 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Log at least one set first. Even a tiny one.',
                              ),
                            ),
                          );
                          return;
                        }
                        context.read<RestTimerCubit>().skip();
                        context.read<ActiveWorkoutCubit>().finish();
                      },
                child: const Text('Finish workout 🏁'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final entry in workout.entries) ...[
          ExerciseCard(
            entry: entry,
            tipLoaded: state.suggestions.containsKey(entry.exercise.id),
            suggestion: state.suggestions[entry.exercise.id],
            onLogSet: () => _logSet(context, entry),
            onRate: () => _rate(context, entry),
          ),
          const SizedBox(height: 12),
        ],
        if (workout.upNext.isNotEmpty) ...[
          Text('Up next from ${workout.plan!.name}', style: text.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in workout.upNext)
                ActionChip(
                  key: Key('up_next_${p.exercise.id}'),
                  avatar: Text(p.exercise.emoji),
                  label: Text('${p.exercise.name} · ${p.dose}'),
                  onPressed: state.busy
                      ? null
                      : () => context.read<ActiveWorkoutCubit>().addExercise(
                          p.exercise,
                        ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          onPressed: state.busy ? null : () => _addExercise(context),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            workout.entries.isEmpty
                ? 'Add your first exercise'
                : 'Add exercise',
          ),
        ),
      ],
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        const Center(child: Text('🎉', style: TextStyle(fontSize: 64))),
        const SizedBox(height: 8),
        Text(
          'Workout complete!',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          volumeComparison(workout.summary.volumeKg),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 24),
        WorkoutReport(workout: workout),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => context.read<ActiveWorkoutCubit>().dismissSummary(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
