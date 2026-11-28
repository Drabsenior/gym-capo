import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pick a number by dragging a ruler, like a kitchen scale. The − and +
/// buttons nudge one step for fine control (and for accessibility).
class RulerPicker extends StatefulWidget {
  const RulerPicker({
    super.key,
    required this.min,
    required this.max,
    required this.step,
    required this.value,
    required this.onChanged,
    required this.unit,
    this.majorEvery = 10,
    this.format,
    this.tickLabel,
  });

  final double min;
  final double max;
  final double step;
  final double value;
  final ValueChanged<double> onChanged;
  final String unit;

  /// A long, labelled tick every this many steps.
  final int majorEvery;

  /// How the big number reads (8000 → "8,000"). Defaults to plain digits.
  final String Function(double value)? format;

  /// How labels under the long ticks read (5000 → "5k").
  final String Function(double value)? tickLabel;

  @override
  State<RulerPicker> createState() => _RulerPickerState();
}

class _RulerPickerState extends State<RulerPicker> {
  static const _spacing = 12.0;

  late ScrollController _controller;
  late double _value;

  /// Where a running −/+ animation is heading, so quick repeated taps add
  /// up instead of all starting from the same tick.
  int? _nudgeTarget;

  int get _count => ((widget.max - widget.min) / widget.step).round() + 1;

  int _indexOf(double v) =>
      ((v.clamp(widget.min, widget.max) - widget.min) / widget.step).round();

  double _valueAt(int i) => widget.min + i * widget.step;

  @override
  void initState() {
    super.initState();
    _value = _valueAt(_indexOf(widget.value));
    _controller = ScrollController(
      initialScrollOffset: _indexOf(_value) * _spacing,
    )..addListener(_onScroll);
  }

  @override
  void didUpdateWidget(RulerPicker old) {
    super.didUpdateWidget(old);
    // The range can move (the target-weight floor follows height). Keep the
    // value inside it and the ruler lined up with the value.
    final wanted = _valueAt(_indexOf(widget.value));
    if (old.min != widget.min || old.max != widget.max || wanted != _value) {
      _value = wanted;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) {
          _controller.jumpTo(_indexOf(_value) * _spacing);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    final index = (_controller.offset / _spacing).round().clamp(0, _count - 1);
    final next = _valueAt(index);
    if (next == _value) return;
    HapticFeedback.selectionClick();
    setState(() => _value = next);
    widget.onChanged(next);
  }

  void _nudge(int direction) {
    final index = ((_nudgeTarget ?? _indexOf(_value)) + direction).clamp(
      0,
      _count - 1,
    );
    _nudgeTarget = index;
    _controller
        .animateTo(
          index * _spacing,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        )
        .whenComplete(() {
          if (_nudgeTarget == index) _nudgeTarget = null;
        });
  }

  /// Long ticks sit on round values (70, 75, 80…) even when the ruler
  /// starts somewhere odd, like a target floor of 66 kg.
  bool _isMultiple(double value, num steps) {
    final unit = widget.step * steps;
    final ratio = value / unit;
    return (ratio - ratio.round()).abs() < 1e-6;
  }

  String _format(double v) =>
      widget.format?.call(v) ??
      (widget.step < 1 ? v.toStringAsFixed(1) : v.round().toString());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _RoundButton(
              key: const Key('ruler_minus'),
              icon: Icons.remove,
              onTap: () => _nudge(-1),
            ),
            const SizedBox(width: 12),
            // Shrinks the number rather than overflowing on narrow phones.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    text: _format(_value),
                    style: theme.textTheme.displayMedium?.copyWith(
                      color: scheme.primary,
                    ),
                    children: [
                      TextSpan(
                        text: ' ${widget.unit}',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  key: const Key('ruler_value'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _RoundButton(
              key: const Key('ruler_plus'),
              icon: Icons.add,
              onTap: () => _nudge(1),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 92,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth / 2 - _spacing / 2;
              return Stack(
                alignment: Alignment.topCenter,
                children: [
                  ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                        Colors.transparent,
                      ],
                      stops: [0, 0.18, 0.82, 1],
                    ).createShader(rect),
                    child: ListView.builder(
                      controller: _controller,
                      scrollDirection: Axis.horizontal,
                      physics: const _SnapPhysics(
                        spacing: _spacing,
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: EdgeInsets.symmetric(horizontal: side),
                      itemExtent: _spacing,
                      itemCount: _count,
                      itemBuilder: (context, i) => CustomPaint(
                        painter: _TickPainter(
                          major: _isMultiple(_valueAt(i), widget.majorEvery),
                          mid: _isMultiple(_valueAt(i), widget.majorEvery / 2),
                          label: _isMultiple(_valueAt(i), widget.majorEvery)
                              ? (widget.tickLabel?.call(_valueAt(i)) ??
                                    _valueAt(i).round().toString())
                              : null,
                          color: scheme.onSurface.withValues(alpha: 0.35),
                          labelStyle: theme.textTheme.labelLarge!.copyWith(
                            color: scheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Container(
                      width: 5,
                      height: 58,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon)),
      ),
    );
  }
}

/// Lands every fling exactly on a tick instead of between two.
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.spacing, super.parent});

  final double spacing;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(spacing: spacing, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    // Where the scroll would coast to on its own, rounded to a tick.
    final coast = super.createBallisticSimulation(position, velocity);
    final projected = coast?.x(10) ?? position.pixels;
    final target = ((projected / spacing).round() * spacing).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter({
    required this.major,
    required this.mid,
    required this.label,
    required this.color,
    required this.labelStyle,
  });

  final bool major;
  final bool mid;
  final String? label;
  final Color color;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final height = major ? 44.0 : (mid ? 30.0 : 18.0);
    final x = size.width / 2;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, height),
      Paint()
        ..color = color
        ..strokeWidth = major ? 2.5 : 1.5
        ..strokeCap = StrokeCap.round,
    );
    if (label != null) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x - painter.width / 2, height + 8));
    }
  }

  @override
  bool shouldRepaint(_TickPainter old) =>
      old.label != label || old.color != color || old.major != major;
}
