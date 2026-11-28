import 'package:flutter/material.dart';

import 'submit_button.dart';

/// One question per screen: back arrow, progress bar, a big emoji, a title,
/// a line of (hopefully funny) explanation, the input, and the main button.
class StepLayout extends StatelessWidget {
  const StepLayout({
    super.key,
    required this.emoji,
    required this.title,
    required this.child,
    this.subtitle,
    this.progress,
    this.onBack,
    this.primaryLabel,
    this.onPrimary,
    this.busy = false,
    this.secondaryLabel,
    this.onSecondary,
    this.actions = const [],
  });

  final String emoji;
  final String title;
  final String? subtitle;
  final Widget child;

  /// 0..1; hidden when null.
  final double? progress;
  final VoidCallback? onBack;
  final String? primaryLabel;

  /// null disables the button (e.g. nothing chosen yet).
  final VoidCallback? onPrimary;
  final bool busy;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    if (onBack != null)
                      IconButton(
                        tooltip: 'Back',
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                      )
                    else
                      const SizedBox(width: 8),
                    const SizedBox(width: 8),
                    Expanded(
                      child: progress == null
                          ? const SizedBox.shrink()
                          : TweenAnimationBuilder<double>(
                              tween: Tween(end: progress),
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, _) => ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: value,
                                  minHeight: 10,
                                  backgroundColor: scheme.surfaceContainerHigh,
                                ),
                              ),
                            ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(emoji, style: const TextStyle(fontSize: 44)),
              const SizedBox(height: 8),
              Text(title, style: theme.textTheme.headlineMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Expanded(child: child),
              if (primaryLabel != null) ...[
                const SizedBox(height: 12),
                SubmitButton(
                  label: primaryLabel!,
                  busy: busy,
                  onPressed: onPrimary,
                ),
              ],
              if (secondaryLabel != null)
                TextButton(
                  onPressed: onSecondary,
                  child: Text(secondaryLabel!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
