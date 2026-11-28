import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/widgets/day_picker.dart';
import 'package:gym_capo/core/widgets/pin_entry.dart';
import 'package:gym_capo/core/widgets/ruler_picker.dart';

import '../../helpers/fakes.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox(height: 700, child: child)),
);

void main() {
  testWidgets('PinEntry completes on the sixth digit', (tester) async {
    String? completed;
    await tester.pumpWidget(_host(PinEntry(onCompleted: (p) => completed = p)));

    await typeOnPad(tester, '25803');
    expect(completed, isNull);

    await tester.tap(find.byKey(const Key('pad_back')));
    await typeOnPad(tester, '36');
    expect(completed, '258036');
  });

  testWidgets('RulerPicker nudges by one step and reports it', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(
      _host(
        RulerPicker(
          min: 35,
          max: 200,
          step: 0.5,
          unit: 'kg',
          value: 70,
          onChanged: values.add,
        ),
      ),
    );

    expect(find.text('70.0 kg', findRichText: true), findsOneWidget);

    await tester.tap(find.byKey(const Key('ruler_plus')));
    await tester.pumpAndSettle();
    expect(values.last, 70.5);

    await tester.tap(find.byKey(const Key('ruler_minus')));
    await tester.tap(find.byKey(const Key('ruler_minus')));
    await tester.pumpAndSettle();
    expect(values.last, 69.5);
  });

  testWidgets('RulerPicker can be dragged', (tester) async {
    double? last;
    await tester.pumpWidget(
      _host(
        RulerPicker(
          min: 120,
          max: 220,
          step: 1,
          unit: 'cm',
          value: 170,
          onChanged: (v) => last = v,
        ),
      ),
    );

    // Dragging left moves the ruler towards bigger numbers (12 px a tick).
    await tester.drag(find.byType(ListView), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(last, greaterThan(170));
    expect(last! % 1, 0, reason: 'snaps to whole ticks');
  });

  testWidgets('DayPicker toggles days', (tester) async {
    var days = <int>{1};
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => DayPicker(
            selected: days,
            onChanged: (d) => setState(() => days = d),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('day_3')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day_1')));
    await tester.pump();
    expect(days, {3});
  });
}
