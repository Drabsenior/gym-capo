import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../../scan/ui/scan_widgets.dart';
import '../data/form_check.dart';
import '../logic/form_check_cubit.dart';

const _watchingLines = [
  'Watching your set in slow motion… 🎥',
  'Checking the bar path with a ruler…',
  'Pretending not to notice the gym mirror selfie…',
];

/// Film a set, get technique feedback. The screen says where the video goes
/// before anything is sent; picking a video is the OK.
class FormCheckPage extends StatelessWidget {
  const FormCheckPage({super.key});

  Future<void> _pick(BuildContext context, {required bool camera}) async {
    final cubit = context.read<FormCheckCubit>();
    final path = await context.read<VideoSource>().pick(camera: camera);
    if (path != null) await cubit.check(path);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FormCheckCubit>();
    return Scaffold(
      appBar: AppBar(title: Text('Form check · ${cubit.exercise.name}')),
      body: BlocBuilder<FormCheckCubit, Loadable<FormFeedback>>(
        builder: (context, state) {
          final feedback = state.data;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (state.loading)
                const ScanLoading(lines: _watchingLines)
              else if (state.error != null)
                ScanErrorView(
                  error: state.error!,
                  onRetry: cubit.retry,
                  onNewPhoto: cubit.reset,
                )
              else if (feedback != null)
                _Feedback(feedback: feedback, onAgain: cubit.reset)
              else
                _Consent(
                  onCamera: () => _pick(context, camera: true),
                  onLibrary: () => _pick(context, camera: false),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Consent extends StatelessWidget {
  const _Consent({required this.onCamera, required this.onLibrary});

  final VoidCallback onCamera;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Before you film 🎬', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          key: const Key('form_consent'),
          color: Brand.sun.withValues(alpha: 0.2),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🔒 Where your video goes',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 6),
                Text(
                  '• It\'s sent to Google\'s Gemini AI to watch, then deleted. '
                  'Gym Capo never stores it.\n'
                  '• On the free AI tier, Google may use it to improve its '
                  'products.\n'
                  '• Feedback is about technique only, never your body.\n'
                  '• It\'s not medical advice: if something hurts, stop and see '
                  'a professional.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tip: film from the side, whole body in frame, one set of up to a minute.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('form_record'),
          onPressed: onCamera,
          icon: const Icon(Icons.videocam_rounded),
          label: const Text('OK, record a set'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('form_library'),
          onPressed: onLibrary,
          icon: const Icon(Icons.video_library_rounded),
          label: const Text('OK, pick a video'),
        ),
      ],
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.feedback, required this.onAgain});

  final FormFeedback feedback;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = feedback;
    if (!f.canSee) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '🔍',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 52),
          ),
          Text(
            "We couldn't see the exercise clearly. Try filming from the side with your whole body in frame.",
            key: const Key('form_cant_see'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onAgain,
            child: const Text('Try another video'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (f.isDemo) ...[const DemoBadge(), const SizedBox(height: 12)],
        if (f.summary != null)
          Text(
            f.summary!,
            key: const Key('form_summary'),
            style: theme.textTheme.titleMedium,
          ),
        if (f.repsSeen != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${f.repsSeen} reps spotted',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (f.stopSigns.isNotEmpty)
          Card(
            key: const Key('form_stop_signs'),
            margin: const EdgeInsets.only(top: 16),
            color: Brand.coral.withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '⛔ Worth fixing before adding weight',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  for (final s in f.stopSigns)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('• $s'),
                    ),
                ],
              ),
            ),
          ),
        if (f.good.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('✅ Done well', style: theme.textTheme.titleMedium),
          for (final g in f.good)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• $g'),
            ),
        ],
        if (f.fixes.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('🔧 Try this next set', style: theme.textTheme.titleMedium),
          for (final fix in f.fixes)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: ListTile(
                title: Text(fix.cue, style: theme.textTheme.titleSmall),
                subtitle: fix.why == null ? null : Text(fix.why!),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'From an AI watching one video: a second opinion, not a coach\'s eye. '
          'The video has been deleted.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: onAgain,
          child: const Text('Check another set'),
        ),
      ],
    );
  }
}
