import 'package:flutter/material.dart';

import '../phone/phone_number.dart';
import 'number_pad.dart';

/// Country chip, the number in big type, and a keypad.
class PhoneEntry extends StatelessWidget {
  const PhoneEntry({
    super.key,
    required this.value,
    required this.onChanged,
    this.error,
  });

  final PhoneNumber value;
  final ValueChanged<PhoneNumber> onChanged;
  final String? error;

  Future<void> _pickCountry(BuildContext context) async {
    final picked = await showModalBottomSheet<Country>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final c in countries)
              ListTile(
                leading: Text(c.flag, style: const TextStyle(fontSize: 28)),
                title: Text(c.name),
                trailing: Text(c.dialCode),
                onTap: () => Navigator.pop(context, c),
              ),
          ],
        ),
      ),
    );
    if (picked != null) onChanged(value.withCountry(picked));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final message = error ?? value.problem;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: message != null ? scheme.error : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Material(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _pickCountry(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Text(
                          value.country.flag,
                          style: const TextStyle(fontSize: 22),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          value.country.dialCode,
                          style: theme.textTheme.titleMedium,
                        ),
                        const Icon(Icons.expand_more, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  value.digits.isEmpty ? '912 345 678' : value.formatted,
                  key: const Key('phone_display'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    letterSpacing: 1.5,
                    color: value.digits.isEmpty
                        ? scheme.onSurface.withValues(alpha: 0.25)
                        : scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              message ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.error,
                fontWeight: FontWeight.w700,
              ),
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
                onDigit: (d) => onChanged(value.add(d)),
                onBackspace: () => onChanged(value.backspace()),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
