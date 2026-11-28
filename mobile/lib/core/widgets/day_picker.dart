import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Seven bubbles, Monday to Sunday. Days are ISO numbers: 1 = Monday.
class DayPicker extends StatelessWidget {
  const DayPicker({super.key, required this.selected, required this.onChanged});

  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var day = 1; day <= 7; day++)
          Semantics(
            label: weekdayNames[day - 1],
            selected: selected.contains(day),
            button: true,
            child: GestureDetector(
              key: Key('day_$day'),
              onTap: () {
                HapticFeedback.selectionClick();
                final next = {...selected};
                next.contains(day) ? next.remove(day) : next.add(day);
                onChanged(next);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected.contains(day)
                      ? scheme.primary
                      : scheme.surfaceContainerHigh,
                ),
                child: Text(
                  weekdayLetters[day - 1],
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: selected.contains(day)
                        ? scheme.onPrimary
                        : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
