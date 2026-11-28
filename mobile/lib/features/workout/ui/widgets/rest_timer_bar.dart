import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/format/format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../logic/rest_timer_cubit.dart';

/// Sits above the tab bar, so the countdown follows you to any tab.
class RestTimerBar extends StatelessWidget {
  const RestTimerBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RestTimerCubit, RestTimerState>(
      listenWhen: (a, b) => a.phase != b.phase,
      listener: (context, state) {
        if (state.phase == RestPhase.done) HapticFeedback.heavyImpact();
      },
      builder: (context, state) {
        final cubit = context.read<RestTimerCubit>();
        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: switch (state.phase) {
            RestPhase.idle => const SizedBox(width: double.infinity),
            RestPhase.running => _Bar(
              color: Brand.ink,
              children: [
                SizedBox.square(
                  dimension: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: state.fraction,
                        strokeWidth: 5,
                        color: Brand.lime,
                        backgroundColor: Colors.white12,
                      ),
                      const Text('😮‍💨', style: TextStyle(fontSize: 18)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        clock(
                          state.remaining + const Duration(milliseconds: 999),
                        ),
                        key: const Key('rest_remaining'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'Resting. Breathe, sip, repeat.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _BarButton(
                  '−15',
                  () => cubit.adjust(const Duration(seconds: -15)),
                ),
                _BarButton(
                  '+15',
                  () => cubit.adjust(const Duration(seconds: 15)),
                ),
                _BarButton('Skip', cubit.skip, strong: true),
              ],
            ),
            RestPhase.done => _Bar(
              color: Brand.lime,
              children: [
                const Text('🔔', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Rest over! Back to it 💪',
                    style: TextStyle(
                      color: Brand.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Brand.ink),
                  onPressed: cubit.dismiss,
                  child: const Text('Got it'),
                ),
              ],
            ),
          },
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color, required this.children});

  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(children: children),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton(this.label, this.onTap, {this.strong = false});

  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: strong ? Brand.lime : Colors.white,
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}
