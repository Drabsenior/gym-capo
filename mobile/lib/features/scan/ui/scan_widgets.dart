import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/choice_card.dart';
import '../../body/data/body_repository.dart';
import '../data/scan.dart';

/// Camera or library, then the photo. Null if the user backed out.
Future<String?> pickScanPhoto(
  BuildContext context, {
  required String title,
  required String subtitle,
}) async {
  final source = context.read<PhotoSource>();
  final camera = await showModalBottomSheet<bool>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            ChoiceCard(
              key: const Key('scan_camera'),
              emoji: '📷',
              title: 'Take a photo',
              subtitle: 'Fill the frame, good light helps',
              selected: false,
              onTap: () => Navigator.pop(context, true),
            ),
            ChoiceCard(
              key: const Key('scan_library'),
              emoji: '🖼️',
              title: 'From your library',
              selected: false,
              onTap: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    ),
  );
  if (camera == null) return null;
  return source.pick(camera: camera);
}

/// The photo being scanned, or a friendly placeholder if it can't be shown.
class ScanPhoto extends StatelessWidget {
  const ScanPhoto({super.key, required this.path, this.height = 220});

  final String path;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          decoration: const BoxDecoration(gradient: Brand.heroGradient),
          alignment: Alignment.center,
          child: const Text('📷', style: TextStyle(fontSize: 56)),
        ),
      ),
    ),
  );
}

/// A progress bar and a rotating joke while the model looks.
class ScanLoading extends StatefulWidget {
  const ScanLoading({super.key, required this.lines});

  final List<String> lines;

  @override
  State<ScanLoading> createState() => _ScanLoadingState();
}

class _ScanLoadingState extends State<ScanLoading> {
  int _line = 0;
  late final Timer _timer = Timer.periodic(
    const Duration(milliseconds: 1800),
    (_) => setState(() => _line = (_line + 1) % widget.lines.length),
  );

  @override
  void initState() {
    super.initState();
    _timer; // start rotating
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: const LinearProgressIndicator(minHeight: 6),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Text(
            widget.lines[_line],
            key: ValueKey(_line),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    ),
  );
}

/// Says so when the canned stand-in answered instead of a real model.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('demo_badge'),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Brand.sun.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Text(
      '🎭 Demo mode: a practice answer, the AI didn\'t really look. '
      'Add a GEMINI_API_KEY on the server for real scans.',
    ),
  );
}

class ConfidenceChip extends StatelessWidget {
  const ConfidenceChip({super.key, required this.confidence});

  final Confidence confidence;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Text(switch (confidence) {
      Confidence.high => '🎯',
      Confidence.medium => '🤔',
      Confidence.low => '🎲',
    }),
    label: Text(confidence.label),
  );
}

/// Why the scan didn't work, and what to do about it.
class ScanErrorView extends StatelessWidget {
  const ScanErrorView({
    super.key,
    required this.error,
    required this.onRetry,
    required this.onNewPhoto,
  });

  final ApiException error;
  final VoidCallback onRetry;
  final VoidCallback onNewPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tired = error.reason == 'daily_limit';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            switch (error.reason) {
              'busy' => '😮‍💨',
              'daily_limit' => '😴',
              'blocked' => '🙈',
              _ => '🤕',
            },
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 52),
          ),
          const SizedBox(height: 8),
          Text(
            error.message,
            key: const Key('scan_error'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 20),
          if (!tired && error.reason != 'blocked')
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          if (!tired) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onNewPhoto,
              child: const Text('Use another photo'),
            ),
          ],
        ],
      ),
    );
  }
}
