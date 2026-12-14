import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Orbit — a planet circles a calm star. Dragging changes the orbit radius
/// (distance from the centre) and speed (horizontal movement); a slider and
/// a trail toggle give precise, accessible control. No failure state.
class OrbitExperience extends StatefulWidget {
  const OrbitExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<OrbitExperience> createState() => _OrbitExperienceState();
}

class _OrbitExperienceState extends State<OrbitExperience>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  double _angle = -math.pi / 3;
  double _radiusFactor = 0.68; // 0.30 .. 0.95 of the available radius
  double _speedFactor = 1.0; // 0.3 .. 2.4
  bool _paused = false;
  bool _showTrail = true;

  /// Trail points in unit space (centre = origin, radius 1 = canvas edge).
  final List<Offset> _trail = <Offset>[];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final double dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (_paused || dt <= 0 || dt > 0.25) return;
    final double motion = widget.settings.reducedMotion ? 0.25 : 1.0;
    setState(() {
      _angle += dt * 0.55 * _speedFactor * motion;
      if (_showTrail) {
        _trail.add(
          Offset(math.cos(_angle), math.sin(_angle)) * _radiusFactor,
        );
        if (_trail.length > 110) _trail.removeAt(0);
      }
    });
  }

  void _reset() {
    setState(() {
      _angle = -math.pi / 3;
      _radiusFactor = 0.68;
      _speedFactor = 1.0;
      _trail.clear();
      _paused = false;
    });
    novaHaptic(widget.settings);
  }

  void _onPan(DragUpdateDetails details, Size size) {
    final Offset centre = Offset(size.width / 2, size.height / 2);
    final double maxR = math.min(size.width, size.height) / 2 - 34;
    if (maxR <= 0) return;
    final double dist = (details.localPosition - centre).distance;
    setState(() {
      _radiusFactor = (dist / maxR).clamp(0.30, 0.95);
      _speedFactor = (_speedFactor + details.delta.dx * 0.004).clamp(0.3, 2.4);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (BuildContext context, Widget? _) {
        final strings = widget.settings.strings;
        final info = experienceById(ExperienceId.orbit);
        return ExperienceShell(
          info: info,
          settings: widget.settings,
          sound: widget.sound,
          footerText: strings.t('orbitHint'),
          onReset: _reset,
          paused: _paused,
          onTogglePause: () {
            setState(() => _paused = !_paused);
            novaHaptic(widget.settings);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final Size size = Size(c.maxWidth, c.maxHeight);
                      return Semantics(
                        label: strings.expPrompt(ExperienceId.orbit),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanUpdate: (DragUpdateDetails d) => _onPan(d, size),
                          onPanEnd: (_) {
                            widget.sound.play('soft');
                            novaHaptic(widget.settings);
                          },
                          child: CustomPaint(
                            size: size,
                            painter: _OrbitPainter(
                              angle: _angle,
                              radiusFactor: _radiusFactor,
                              trail: _showTrail
                                  ? List<Offset>.of(_trail)
                                  : const <Offset>[],
                              color: info.color,
                              dark: Theme.of(context).brightness ==
                                  Brightness.dark,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    const Icon(Icons.speed_rounded, size: 20),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 96),
                      child: Text(
                        strings.t('speed'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: _speedFactor,
                        min: 0.3,
                        max: 2.4,
                        divisions: 21,
                        label: '×${_speedFactor.toStringAsFixed(1)}',
                        onChanged: (double v) =>
                            setState(() => _speedFactor = v),
                        onChangeEnd: (_) => novaHaptic(widget.settings),
                      ),
                    ),
                    Text('×${_speedFactor.toStringAsFixed(1)}'),
                  ],
                ),
                Row(
                  children: <Widget>[
                    const Icon(Icons.route_rounded, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.t('trail'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Switch(
                      value: _showTrail,
                      onChanged: (bool v) {
                        setState(() {
                          _showTrail = v;
                          if (!v) _trail.clear();
                        });
                        novaHaptic(widget.settings);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({
    required this.angle,
    required this.radiusFactor,
    required this.trail,
    required this.color,
    required this.dark,
  });

  final double angle;
  final double radiusFactor;
  final List<Offset> trail;
  final Color color;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height / 2);
    // Inset keeps the planet glow and its moon inside the canvas.
    final double maxR = math.min(size.width, size.height) / 2 - 34;
    if (maxR <= 0) return;

    // Deterministic star field.
    final math.Random rng = math.Random(7);
    final Paint starPaint = Paint();
    for (int i = 0; i < 70; i++) {
      final Offset p = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      starPaint.color = (dark ? Colors.white : color)
          .withValues(alpha: 0.10 + rng.nextDouble() * 0.30);
      canvas.drawCircle(p, 0.8 + rng.nextDouble() * 1.4, starPaint);
    }

    // Guide rings.
    final Paint ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final double f in <double>[0.45, 0.68, 0.95]) {
      ringPaint.color = color.withValues(alpha: 0.14);
      canvas.drawCircle(centre, maxR * f, ringPaint);
    }
    ringPaint
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1.6;
    canvas.drawCircle(centre, maxR * radiusFactor, ringPaint);

    // Trail, fading towards the tail.
    for (int i = 0; i < trail.length; i++) {
      final double t = trail.length <= 1 ? 1 : i / (trail.length - 1);
      final Offset p = centre + trail[i] * maxR;
      canvas.drawCircle(
        p,
        1.5 + 4.5 * t,
        Paint()..color = color.withValues(alpha: 0.05 + 0.40 * t),
      );
    }

    // Central star with a soft glow.
    canvas.drawCircle(
      centre,
      34,
      Paint()..color = const Color(0xFFEBCB83).withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      centre,
      20,
      Paint()..color = const Color(0xFFEBCB83).withValues(alpha: 0.35),
    );
    canvas.drawCircle(centre, 13, Paint()..color = const Color(0xFFF6DFA7));

    // Planet, with a highlight and a small moon.
    final Offset planet =
        centre + Offset(math.cos(angle), math.sin(angle)) * maxR * radiusFactor;
    canvas.drawCircle(
      planet,
      26,
      Paint()..color = color.withValues(alpha: 0.22),
    );
    canvas.drawCircle(planet, 16, Paint()..color = color);
    canvas.drawCircle(
      planet + const Offset(-5, -5),
      6,
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
    final Offset moon =
        planet + Offset(math.cos(angle * 3.2), math.sin(angle * 3.2)) * 27;
    canvas.drawCircle(moon, 4.5, Paint()..color = const Color(0xFFDCE9F5));
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.angle != angle ||
      old.radiusFactor != radiusFactor ||
      old.trail.length != trail.length ||
      old.color != color ||
      old.dark != dark;
}
