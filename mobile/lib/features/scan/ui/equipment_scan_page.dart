import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../data/scan.dart';
import '../logic/equipment_scan_cubit.dart';
import 'scan_widgets.dart';

const _lookingLines = [
  'Squinting at the weight stack… 🧐',
  "Checking it's not a very fancy coat rack…",
  'Asking the machine its name politely…',
  'Reading the sticker nobody reads…',
];

/// Point the camera at a machine, get how to use it.
class EquipmentScanPage extends StatelessWidget {
  const EquipmentScanPage({super.key});

  Future<void> _newPhoto(BuildContext context) async {
    final path = await pickScanPhoto(
      context,
      title: "What's this machine? 📷",
      subtitle: 'One machine per photo works best.',
    );
    if (path != null && context.mounted) {
      context.pushReplacement(Routes.scanEquipment, extra: path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EquipmentScanCubit>();
    return Scaffold(
      appBar: AppBar(title: const Text("What's this machine?")),
      body: BlocBuilder<EquipmentScanCubit, Loadable<EquipmentScan>>(
        builder: (context, state) {
          final scan = state.data;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              ScanPhoto(
                path: cubit.photoPath,
                height: scan?.recognized ?? false ? 160 : 220,
              ),
              if (state.loading)
                const ScanLoading(lines: _lookingLines)
              else if (state.error != null)
                ScanErrorView(
                  error: state.error!,
                  onRetry: cubit.scan,
                  onNewPhoto: () => _newPhoto(context),
                )
              else if (scan != null && scan.equipment != null)
                _Answer(scan: scan, detail: scan.equipment!)
              else if (scan != null)
                _NotSure(scan: scan, onNewPhoto: () => _newPhoto(context)),
            ],
          );
        },
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({required this.scan, required this.detail});

  final EquipmentScan scan;
  final EquipmentDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final faded = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            Text(detail.brief.emoji, style: const TextStyle(fontSize: 40)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                detail.brief.name,
                key: const Key('equipment_name'),
                style: theme.textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (scan.pickedByHand)
              const Chip(avatar: Text('👆'), label: Text('You picked it'))
            else
              ConfidenceChip(confidence: scan.confidence),
            for (final m in detail.muscles) Chip(label: Text(m)),
          ],
        ),
        if (scan.isDemo) ...[const SizedBox(height: 8), const DemoBadge()],
        if (!scan.pickedByHand && scan.seen.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '👀 ${scan.seen}',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text('How to use it', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final (i, step) in detail.steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: Brand.lime,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Brand.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(step, style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Card(
          color: Brand.sun.withValues(alpha: 0.18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🛡️ Safety first', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                for (final tip in detail.tips)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $tip'),
                  ),
              ],
            ),
          ),
        ),
        if (detail.exercises.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Exercises on it', style: theme.textTheme.titleLarge),
          for (final e in detail.exercises)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: ListTile(
                title: Text(e.name),
                subtitle: Text(e.category),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('${Routes.library}/${e.id}'),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'The AI only recognised the machine. The how-to and tips are from '
          "Gym Capo's own guide.",
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: faded),
        ),
      ],
    );
  }
}

class _NotSure extends StatelessWidget {
  const _NotSure({required this.scan, required this.onNewPhoto});

  final EquipmentScan scan;
  final VoidCallback onNewPhoto;

  Future<void> _choose(BuildContext context, String key) async {
    final error = await context.read<EquipmentScanCubit>().choose(key);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _pickYourself(BuildContext context) async {
    final cubit = context.read<EquipmentScanCubit>();
    final key = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: FutureBuilder<List<EquipmentBrief>>(
          future: cubit.everything(),
          builder: (context, snapshot) {
            final all = snapshot.data;
            if (all == null) {
              return Center(
                child: snapshot.hasError
                    ? const Text("Couldn't load the list.")
                    : const CircularProgressIndicator(),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                for (final e in all)
                  ListTile(
                    leading: Text(
                      e.emoji,
                      style: const TextStyle(fontSize: 26),
                    ),
                    title: Text(e.name),
                    onTap: () => Navigator.pop(context, e.key),
                  ),
              ],
            );
          },
        ),
      ),
    );
    if (key != null && context.mounted) await _choose(context, key);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        const Text(
          '🤔',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 48),
        ),
        Text(
          scan.maybe.isEmpty
              ? "Hmm, that one has me stumped."
              : 'Not 100% sure. Is it one of these?',
          key: const Key('not_sure'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        if (scan.seen.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            '👀 ${scan.seen}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        if (scan.isDemo) ...[const SizedBox(height: 8), const DemoBadge()],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final m in scan.maybe)
              ActionChip(
                key: Key('maybe_${m.key}'),
                avatar: Text(m.emoji),
                label: Text(m.name),
                onPressed: () => _choose(context, m.key),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => _pickYourself(context),
          icon: const Icon(Icons.list_rounded),
          label: const Text('Pick it from the list'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onNewPhoto,
          child: const Text('Try another photo'),
        ),
      ],
    );
  }
}
