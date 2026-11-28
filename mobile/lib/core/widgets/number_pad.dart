import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A big on-screen keypad. Used for phone numbers and PINs so the system
/// keyboard never covers half the screen.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final bool enabled;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['', '0', '<'],
  ];

  @override
  Widget build(BuildContext context) {
    // Fixed width so it can sit in a FittedBox and scale as one piece.
    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [for (final key in row) _key(context, key)],
              ),
            ),
        ],
      ),
    );
  }

  Widget _key(BuildContext context, String key) {
    if (key.isEmpty) return const SizedBox(width: 76, height: 68);
    final scheme = Theme.of(context).colorScheme;
    final isBack = key == '<';

    return SizedBox(
      width: 76,
      height: 68,
      child: Material(
        color: isBack ? Colors.transparent : scheme.surfaceContainerHigh,
        shape: const StadiumBorder(),
        child: InkWell(
          key: Key(isBack ? 'pad_back' : 'pad_$key'),
          customBorder: const StadiumBorder(),
          onTap: !enabled
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  isBack ? onBackspace() : onDigit(key);
                },
          child: Center(
            child: isBack
                ? Icon(Icons.backspace_outlined, color: scheme.onSurface)
                : Text(
                    key,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
