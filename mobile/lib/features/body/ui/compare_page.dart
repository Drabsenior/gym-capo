import 'package:flutter/material.dart';

import '../../../core/format/format.dart';
import '../../../core/format/format.dart' as format show days;
import '../../../core/theme/app_theme.dart';
import '../data/body.dart';
import 'photo_image.dart';

/// Before and after: side by side, or one over the other with a handle to
/// drag across.
class ComparePage extends StatefulWidget {
  const ComparePage({super.key, required this.before, required this.after});

  final BodyPhoto before;
  final BodyPhoto after;

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  bool _slider = false;
  double _split = 0.5;

  String get _summary {
    final days = widget.after.takenOn.difference(widget.before.takenOn).inDays;
    final a = widget.before.weightKg;
    final b = widget.after.weightKg;
    final weight = a != null && b != null ? ' · ${signedKg(b - a)}' : '';
    return days == 0 ? 'Same day$weight' : '${format.days(days)} apart$weight';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final samePose = widget.before.pose == widget.after.pose;
    return Scaffold(
      appBar: AppBar(title: const Text('Compare')),
      body: SafeArea(
        child: Column(
          children: [
            Text(
              _summary,
              key: const Key('compare_summary'),
              style: theme.textTheme.titleLarge,
            ),
            if (!samePose)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'Heads up: different poses. Same pose compares best.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Side by side')),
                ButtonSegment(value: true, label: Text('Slider')),
              ],
              selected: {_slider},
              onSelectionChanged: (v) => setState(() => _slider = v.first),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _slider ? _sliderView() : _sideBySide(theme),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _label(ThemeData theme, String title, BodyPhoto p) => Column(
    children: [
      Text(title, style: theme.textTheme.labelLarge),
      Text(
        '${dayMonth(p.takenOn)}${p.weightKg != null ? ' · ${kg(p.weightKg!)}' : ''}',
        style: theme.textTheme.bodySmall,
      ),
    ],
  );

  Widget _sideBySide(ThemeData theme) => Row(
    children: [
      for (final (title, photo) in [
        ('Before', widget.before),
        ('After', widget.after),
      ])
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: PhotoImage(id: photo.id, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: 6),
                _label(theme, title, photo),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _sliderView() => LayoutBuilder(
    builder: (context, box) {
      final x = box.maxWidth * _split;
      return GestureDetector(
        key: const Key('compare_slider'),
        onHorizontalDragUpdate: (d) => setState(
          () => _split = (_split + d.delta.dx / box.maxWidth).clamp(0.0, 1.0),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PhotoImage(id: widget.after.id, fit: BoxFit.cover),
              // The "before" photo, cut off at the handle.
              ClipRect(
                clipper: _LeftOf(x),
                child: PhotoImage(id: widget.before.id, fit: BoxFit.cover),
              ),
              Positioned(
                left: x - 2,
                top: 0,
                bottom: 0,
                child: Container(width: 4, color: Brand.lime),
              ),
              Positioned(
                left: x - 22,
                top: box.maxHeight / 2 - 22,
                child: const CircleAvatar(
                  radius: 22,
                  backgroundColor: Brand.lime,
                  child: Icon(Icons.swap_horiz_rounded, color: Brand.ink),
                ),
              ),
              const Positioned(left: 12, top: 12, child: _Tag('Before')),
              const Positioned(right: 12, top: 12, child: _Tag('After')),
            ],
          ),
        ),
      );
    },
  );
}

class _LeftOf extends CustomClipper<Rect> {
  _LeftOf(this.x);
  final double x;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, x, size.height);

  @override
  bool shouldReclip(_LeftOf old) => old.x != x;
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Brand.night.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
    ),
  );
}
