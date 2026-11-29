import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';

import '../../../core/state/loadable.dart';
import '../../../core/time/clock.dart';
import '../data/progress.dart';
import '../logic/progress_cubits.dart';
import 'sheets.dart';
import 'widgets/milestones_section.dart';
import 'widgets/steps_card.dart';
import 'widgets/weight_card.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  // Asked once: is there an Apple Health / Health Connect on this phone?
  late final Future<bool> _healthAvailable = context
      .read<HealthSyncCubit>()
      .available();

  Future<void> _refresh() => Future.wait([
    context.read<WeightCubit>().load(),
    context.read<StepsCubit>().load(),
    context.read<MilestonesCubit>().load(),
  ]);

  /// Weigh-ins and steps move milestone progress, so those reload too.
  Future<String?> _andMilestones(Future<String?> change) async {
    final error = await change;
    if (error == null && mounted) await context.read<MilestonesCubit>().load();
    return error;
  }

  Future<void> _sheet(Widget sheet) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => sheet,
  );

  void _logWeight(WeightHistory? history) {
    final cubit = context.read<WeightCubit>();
    final s = history?.summary;
    _sheet(
      LogWeightSheet(
        startKg: s?.latestKg ?? s?.startKg ?? 75,
        today: context.read<Clock>().now(),
        onSave: (day, kg) => _andMilestones(cubit.log(day, kg)),
      ),
    );
  }

  void _addSteps(StepHistory? history) {
    final cubit = context.read<StepsCubit>();
    _sheet(
      LogStepsSheet(
        initial: history?.summary.average == 0
            ? 6000
            : history?.summary.average ?? 6000,
        today: context.read<Clock>().now(),
        onSave: (day, steps) => _andMilestones(cubit.log(day, steps)),
      ),
    );
  }

  void _stepGoal(StepHistory? history) {
    final cubit = context.read<StepsCubit>();
    _sheet(
      StepGoalSheet(goal: history?.summary.goal ?? 8000, onSave: cubit.setGoal),
    );
  }

  void _newMilestone() {
    final cubit = context.read<MilestonesCubit>();
    final weight = context.read<WeightCubit>().state.data?.summary;
    _sheet(
      NewMilestoneSheet(
        currentKg: weight?.latestKg ?? weight?.startKg,
        targetKg: weight?.targetKg,
        onSave: (type, target, exerciseId) =>
            cubit.create(type, target, exerciseId: exerciseId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: BlocListener<HealthSyncCubit, HealthSyncState>(
          listener: (context, state) {
            if (state is HealthSyncDone) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.message)));
              _refresh();
            }
          },
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Text('Progress', style: theme.textTheme.headlineMedium),
                Text(
                  "Numbers don't lie. Scales sometimes do.",
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 16),
                BlocBuilder<WeightCubit, Loadable<WeightHistory>>(
                  builder: (context, state) => _section(
                    state,
                    (history) => WeightCard(
                      history: history,
                      days: context.read<WeightCubit>().days,
                      onDays: context.read<WeightCubit>().showDays,
                      onLog: () => _logWeight(history),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                BlocBuilder<StepsCubit, Loadable<StepHistory>>(
                  builder: (context, state) => _section(
                    state,
                    (history) => StepsCard(
                      history: history,
                      onAdd: () => _addSteps(history),
                      onGoal: () => _stepGoal(history),
                      syncButton: _SyncButton(available: _healthAvailable),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _BodyLinks(),
                const SizedBox(height: 20),
                BlocBuilder<MilestonesCubit, Loadable<List<Milestone>>>(
                  builder: (context, state) => _section(
                    state,
                    (milestones) => MilestonesSection(
                      milestones: milestones,
                      onNew: _newMilestone,
                      onDelete: (m) =>
                          context.read<MilestonesCubit>().delete(m.id),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Spinner on the first load, the error if there's nothing to show, the
  /// content otherwise (even if a refresh just failed).
  Widget _section<T>(Loadable<T> state, Widget Function(T data) build) {
    final data = state.data;
    if (data != null) return build(data);
    if (state.error != null) {
      return Card(
        child: ListTile(
          leading: const Text('🙈', style: TextStyle(fontSize: 26)),
          title: Text(state.error!.message),
          trailing: IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _SyncButton extends StatelessWidget {
  const _SyncButton({required this.available});

  final Future<bool> available;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HealthSyncCubit>();
    return FutureBuilder<bool>(
      future: available,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: BlocBuilder<HealthSyncCubit, HealthSyncState>(
              builder: (context, state) => FilledButton.tonalIcon(
                key: const Key('health_sync'),
                onPressed: state is HealthSyncRunning ? null : cubit.sync,
                icon: state is HealthSyncRunning
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.favorite_rounded),
                label: FittedBox(child: Text('Sync ${cubit.source}')),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Ways into the private photo timeline and the supplements list.
class _BodyLinks extends StatelessWidget {
  const _BodyLinks();

  @override
  Widget build(BuildContext context) {
    Widget tile(String emoji, String title, String subtitle, String route) =>
        Expanded(
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => context.push(route),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(height: 6),
                    Text(title, style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return Row(
      children: [
        tile('📸', 'Body photos', 'Private, side by side', Routes.bodyPhotos),
        const SizedBox(width: 12),
        tile(
          '💊',
          'Supplements & diet',
          'What you started, when',
          Routes.lifestyle,
        ),
      ],
    );
  }
}
