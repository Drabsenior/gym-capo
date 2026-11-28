import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'number_pad.dart';

/// Six dots and a keypad. Calls [onCompleted] as soon as the last digit is
/// in, with no "submit" button. When [error] changes to a new message the
/// dots shake and clear, like a phone's lock screen.
class PinEntry extends StatefulWidget {
  const PinEntry({
    super.key,
    required this.onCompleted,
    this.length = 6,
    this.error,
    this.busy = false,
  });

  final ValueChanged<String> onCompleted;
  final int length;
  final String? error;
  final bool busy;

  @override
  State<PinEntry> createState() => _PinEntryState();
}

class _PinEntryState extends State<PinEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  String _pin = '';
  bool _showError = true;

  @override
  void didUpdateWidget(PinEntry old) {
    super.didUpdateWidget(old);
    if (widget.error != null && widget.error != old.error) {
      HapticFeedback.heavyImpact();
      _shake.forward(from: 0);
      setState(() {
        _pin = '';
        _showError = true;
      });
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _add(String digit) {
    if (widget.busy || _pin.length >= widget.length) return;
    setState(() {
      _pin += digit;
      _showError = false;
    });
    if (_pin.length == widget.length) widget.onCompleted(_pin);
  }

  void _backspace() {
    if (widget.busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final error = _showError ? widget.error : null;

    return Column(
      children: [
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            final t = _shake.value;
            final dx = math.sin(t * math.pi * 5) * 14 * (1 - t);
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: i < _pin.length ? 20 : 16,
                  height: i < _pin.length ? 20 : 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: error != null
                        ? scheme.error
                        : i < _pin.length
                        ? scheme.primary
                        : scheme.surfaceContainerHigh,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 44,
          child: widget.busy
              ? const Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                )
              : Text(
                  error ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
        // The keypad takes the space that's left and shrinks on small
        // screens instead of overflowing.
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: NumberPad(
                onDigit: _add,
                onBackspace: _backspace,
                enabled: !widget.busy,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
