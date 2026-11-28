import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/notifications/notifier.dart';
import '../../../core/theme/app_theme.dart';
import '../data/milestone_feed.dart';
import '../data/progress.dart';

/// Sits above the whole app. When a milestone comes in from any request, it
/// posts a notification and covers the screen with a celebration until the
/// user taps it away. Several at once are shown one after another.
class CelebrationHost extends StatefulWidget {
  const CelebrationHost({
    super.key,
    required this.feed,
    required this.notifier,
    required this.child,
  });

  final MilestoneFeed feed;
  final Notifier notifier;
  final Widget child;

  @override
  State<CelebrationHost> createState() => _CelebrationHostState();
}

class _CelebrationHostState extends State<CelebrationHost> {
  final _queue = <Milestone>[];
  late final StreamSubscription<Milestone> _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.feed.stream.listen((m) {
      widget.notifier.showMilestone(m.title);
      HapticFeedback.heavyImpact();
      setState(() => _queue.add(m));
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_queue.isNotEmpty)
          Positioned.fill(
            child: _Celebration(
              key: ValueKey(_queue.first.id),
              milestone: _queue.first,
              onDone: () => setState(() => _queue.removeAt(0)),
            ),
          ),
      ],
    );
  }
}

const _cheers = [
  'Told you so.',
  'Somebody call the newspapers.',
  'Your future self says thanks.',
  'The gym mirror is impressed.',
  'Legend behaviour, honestly.',
];

class _Celebration extends StatefulWidget {
  const _Celebration({
    super.key,
    required this.milestone,
    required this.onDone,
  });

  final Milestone milestone;
  final VoidCallback onDone;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();
  late final _cheer = _cheers[Random().nextInt(_cheers.length)];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pop = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.35, curve: Curves.elasticOut),
    );

    return Material(
      color: Brand.night.withValues(alpha: 0.75),
      child: InkWell(
        onTap: widget.onDone,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _Confetti(_controller)),
              ),
            ),
            Center(
              child: ScaleTransition(
                scale: pop,
                child: Container(
                  key: const Key('milestone_celebration'),
                  margin: const EdgeInsets.all(28),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                  decoration: BoxDecoration(
                    gradient: Brand.heroGradient,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🏆', style: TextStyle(fontSize: 72)),
                      const SizedBox(height: 8),
                      Text(
                        'MILESTONE UNLOCKED',
                        style: text.labelLarge?.copyWith(
                          color: Brand.lime,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.milestone.title,
                        textAlign: TextAlign.center,
                        style: text.headlineMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _cheer,
                        textAlign: TextAlign.center,
                        style: text.bodyLarge?.copyWith(color: Colors.white70),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Brand.lime,
                          foregroundColor: Brand.ink,
                        ),
                        onPressed: widget.onDone,
                        child: const Text('Heck yes 🙌'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confetti falling once from the top. Pieces are placed by a fixed seed,
/// so every celebration looks a little different but never random mid-fall.
class _Confetti extends CustomPainter {
  _Confetti(this.progress) : super(repaint: progress);

  final Animation<double> progress;
  static const _colors = [
    Brand.lime,
    Brand.sun,
    Brand.violetBright,
    Brand.coral,
    Colors.white,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(7);
    final t = progress.value;
    final paint = Paint();
    for (var i = 0; i < 90; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = 0.6 + rnd.nextDouble() * 0.8;
      final y = -20 + (size.height + 40) * (t * speed);
      final wobble = sin((t * 8 + i) * pi) * 12;
      paint.color = _colors[i % _colors.length].withValues(alpha: 1 - t * 0.6);
      canvas.save();
      canvas.translate(x + wobble, y);
      canvas.rotate(t * 10 + i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -7, 8, 14),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti old) => false;
}
