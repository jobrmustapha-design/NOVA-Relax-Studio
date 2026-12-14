import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Slow Spin — a mandala drawn entirely in code. Drag to turn it; on
/// release it keeps gliding with soft inertia and slowly settles back to
/// a barely-moving drift. Fully pausable.
class SlowSpinExperience extends StatefulWidget {
  const SlowSpinExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<SlowSpinExperience> createState() => _SlowSpinExperienceState();
}

class _SlowSpinExperienceState extends State<SlowSpinExperience>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _angle = 0;

  /// Angular velocity in radians per second.
  double _velocity = 0;
  bool _paused = false;
  bool _dragging = false;
  Duration? _lastElapsed;
  double? _lastPointerAngle;
  DateTime? _lastMoveTime;

  bool get _reduced => widget.settings.reducedMotion;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.settings.addListener(_onSettingsChanged);
    _ensureTicker();
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _ticker.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    if (_reduced) {
      // Calm everything down right away when reduced motion turns on.
      _velocity = _velocity.clamp(-0.8, 0.8);
    }
    _ensureTicker();
    setState(() {});
  }

  void _ensureTicker() {
    final needed = !_paused && (_velocity.abs() > 0.02 || !_reduced);
    if (needed && !_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    } else if (!needed && _ticker.isActive) {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  void _onTick(Duration elapsed) {
    final last = _lastElapsed;
    _lastElapsed = elapsed;
    if (last == null || _paused) return;
    final dt = ((elapsed - last).inMicroseconds / 1000000).clamp(0.0, 0.05);
    if (dt <= 0 || _dragging) return;

    if (_velocity.abs() > 0.02) {
      _angle += _velocity * dt;
      // Exponential decay: a long, soft glide rather than a hard stop.
      final friction = _reduced ? 1.8 : 0.55;
      _velocity *= math.exp(-friction * dt);
      if (_velocity.abs() <= 0.02) _velocity = 0;
    } else if (!_reduced) {
      // Resting drift: one full turn in roughly two minutes.
      _angle += 0.055 * dt;
    }
    if (mounted) setState(() {});
    _ensureTicker();
  }

  double _pointerAngle(Offset local, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    return math.atan2(local.dy - centre.dy, local.dx - centre.dx);
  }

  static double _normalizeDelta(double delta) {
    var d = delta;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d < -math.pi) {
      d += 2 * math.pi;
    }
    return d;
  }

  void _onPanStart(DragStartDetails details, Size size) {
    if (_paused) return;
    _dragging = true;
    _velocity = 0;
    _lastPointerAngle = _pointerAngle(details.localPosition, size);
    _lastMoveTime = DateTime.now();
    unawaited(widget.sound.play('soft'));
    novaHaptic(widget.settings);
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (_paused || !_dragging) return;
    final angle = _pointerAngle(details.localPosition, size);
    final lastAngle = _lastPointerAngle;
    if (lastAngle == null) {
      _lastPointerAngle = angle;
      return;
    }
    final delta = _normalizeDelta(angle - lastAngle);
    _lastPointerAngle = angle;
    _angle += delta;

    final now = DateTime.now();
    final lastTime = _lastMoveTime;
    _lastMoveTime = now;
    if (lastTime != null) {
      final dt = now.difference(lastTime).inMicroseconds / 1000000;
      if (dt > 0.004) {
        final instant = (delta / dt).clamp(-6.0, 6.0);
        _velocity = _velocity * 0.65 + instant * 0.35;
      }
    }
    setState(() {});
  }

  void _onPanEnd(DragEndDetails _) {
    _dragging = false;
    _lastPointerAngle = null;
    _lastMoveTime = null;
    if (_paused) {
      _velocity = 0;
      return;
    }
    if (_reduced) {
      // Almost no carry-over when reduced motion is on.
      _velocity = (_velocity * 0.25).clamp(-0.8, 0.8);
    } else {
      _velocity = _velocity.clamp(-4.5, 4.5);
    }
    if (_velocity.abs() > 0.5) {
      unawaited(widget.sound.play('soft'));
      novaHaptic(widget.settings);
    }
    _ensureTicker();
  }

  void _togglePause() {
    setState(() {
      _paused = !_paused;
      if (_paused) _velocity = 0;
    });
    _ensureTicker();
    novaHaptic(widget.settings);
  }

  void _reset() {
    setState(() {
      _angle = 0;
      _velocity = 0;
    });
    _ensureTicker();
    unawaited(widget.sound.play('soft'));
    novaHaptic(widget.settings);
  }

  void _nudge(double delta) {
    if (_paused) return;
    setState(() => _angle += delta);
    novaHaptic(widget.settings);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final info = experienceById(ExperienceId.slowSpin);
    final theme = Theme.of(context);
    final degrees = ((_angle * 180 / math.pi) % 360).round();

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      onReset: _reset,
      paused: _paused,
      onTogglePause: _togglePause,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          children: [
            Text(
              strings.t('spinHint'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = math.min(
                    math.min(constraints.maxWidth, constraints.maxHeight),
                    520.0,
                  );
                  final size = Size(side, side);
                  return Center(
                    child: Semantics(
                      container: true,
                      label: strings.t('spinHint'),
                      value: '$degrees°',
                      increasedValue: '${degrees + 15}°',
                      decreasedValue: '${degrees - 15}°',
                      onIncrease: () => _nudge(math.pi / 12),
                      onDecrease: () => _nudge(-math.pi / 12),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (d) => _onPanStart(d, size),
                        onPanUpdate: (d) => _onPanUpdate(d, size),
                        onPanEnd: _onPanEnd,
                        onPanCancel: () => _onPanEnd(DragEndDetails()),
                        child: SizedBox(
                          width: side,
                          height: side,
                          child: CustomPaint(
                            painter: _MandalaPainter(
                              angle: _angle,
                              isDark: theme.brightness == Brightness.dark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: _togglePause,
              icon: Icon(
                _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              ),
              label: Text(strings.t(_paused ? 'resume' : 'pause')),
            ),
          ],
        ),
      ),
    );
  }
}

class _MandalaPainter extends CustomPainter {
  _MandalaPainter({required this.angle, required this.isDark});

  final double angle;
  final bool isDark;

  static const List<Color> _colors = <Color>[
    Color(0xFFEBCB83), // gold
    Color(0xFF69DCE4), // cyan
    Color(0xFFD4B9F5), // violet
    Color(0xFFE8A9A1), // coral
    Color(0xFF77D8C2), // mint
    Color(0xFF76BDEB), // blue
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 6;
    if (radius <= 0) return;

    // Soft halo behind the mandala (does not rotate).
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _colors[0].withValues(alpha: isDark ? 0.16 : 0.20),
            _colors[0].withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: centre, radius: radius)),
    );

    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(angle);

    // Concentric guide rings.
    for (final fraction in const [0.97, 0.79, 0.47]) {
      canvas.drawCircle(
        Offset.zero,
        radius * fraction,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = _colors[0].withValues(alpha: 0.30),
      );
    }

    // Outer ring of alternating dots.
    for (var i = 0; i < 24; i++) {
      final a = i * 2 * math.pi / 24;
      final pos = Offset(
        math.cos(a) * radius * 0.885,
        math.sin(a) * radius * 0.885,
      );
      canvas.drawCircle(
        pos,
        i.isEven ? radius * 0.020 : radius * 0.012,
        Paint()
          ..color = _colors[i % _colors.length]
              .withValues(alpha: i.isEven ? 0.85 : 0.55),
      );
    }

    // Twelve outer petals.
    for (var i = 0; i < 12; i++) {
      canvas.save();
      canvas.rotate(i * 2 * math.pi / 12);
      final petalRect = Rect.fromCenter(
        center: Offset(0, -radius * 0.62),
        width: radius * 0.21,
        height: radius * 0.44,
      );
      final color = _colors[i % _colors.length];
      canvas.drawOval(
        petalRect,
        Paint()..color = color.withValues(alpha: isDark ? 0.26 : 0.32),
      );
      canvas.drawOval(
        petalRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color.withValues(alpha: 0.70),
      );
      canvas.restore();
    }

    // Six coloured arcs between the petal layers.
    for (var i = 0; i < 6; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 0.70),
        i * math.pi / 3 + 0.14,
        math.pi / 3 - 0.28,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = _colors[i].withValues(alpha: 0.80),
      );
    }

    // Eight inner petals, offset by half a step.
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * 2 * math.pi / 8 + math.pi / 8);
      final petalRect = Rect.fromCenter(
        center: Offset(0, -radius * 0.335),
        width: radius * 0.17,
        height: radius * 0.31,
      );
      final color = _colors[(i + 2) % _colors.length];
      canvas.drawOval(
        petalRect,
        Paint()..color = color.withValues(alpha: isDark ? 0.38 : 0.44),
      );
      canvas.drawOval(
        petalRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = color.withValues(alpha: 0.75),
      );
      canvas.restore();
    }

    // Small satellites on the inner ring.
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + math.pi / 6;
      canvas.drawCircle(
        Offset(math.cos(a) * radius * 0.47, math.sin(a) * radius * 0.47),
        radius * 0.028,
        Paint()..color = _colors[i].withValues(alpha: 0.9),
      );
    }

    // Centre orb.
    canvas.drawCircle(
      Offset.zero,
      radius * 0.155,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _colors[0].withValues(alpha: 0.95),
            _colors[3].withValues(alpha: 0.75),
          ],
        ).createShader(
          Rect.fromCircle(center: Offset.zero, radius: radius * 0.155),
        ),
    );
    canvas.drawCircle(
      Offset.zero,
      radius * 0.155,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _colors[0].withValues(alpha: 0.9),
    );
    canvas.drawCircle(
      Offset.zero,
      radius * 0.045,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MandalaPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.isDark != isDark;
}
