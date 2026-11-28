import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/format/format.dart';
import '../../../../core/time/clock.dart';

/// "23:45" since [since], redrawn every second from the app's Clock.
class ElapsedLabel extends StatelessWidget {
  const ElapsedLabel({super.key, required this.since, this.style});

  final DateTime since;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final clock_ = context.read<Clock>();
    return StreamBuilder<void>(
      stream: clock_.ticks,
      builder: (context, _) {
        final elapsed = clock_.now().difference(since);
        return Text(
          clock(elapsed.isNegative ? Duration.zero : elapsed),
          style: style,
        );
      },
    );
  }
}
