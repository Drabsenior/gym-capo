import 'package:flutter/material.dart';

/// Saves and returns an error message, or null when it worked.
typedef Submit = Future<String?> Function();

/// Every bottom sheet in the app ends the same way: a button that saves, shows a spinner
/// while it does, and either closes the sheet or shows why it couldn't.
class SheetFrame extends StatefulWidget {
  const SheetFrame({
    super.key,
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
  State<SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<SheetFrame> {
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
