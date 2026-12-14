import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

class _ShootingStar {
  _ShootingStar({
    required this.position,
    required this.velocity,
    required this.hue,
  });

  /// Position in unit space (0..1 across the canvas).
  Offset position;

  /// Velocity in unit space per second.
  final Offset velocity;
  final Color hue;
  double age = 0;

  static const double life = 3.2;

  double get opacity => (1 - age / life).clamp(0.0, 1.0);
  bool get done => age >= life;
}

/// Star Drift — a quiet night sky. Tap anywhere to release a shooting star
/// that drifts away with a soft trail. A gentle counter keeps the moment.
class StarDriftExperience extends StatefulWidget {
  const StarDriftExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<StarDriftExperience> createState() => _StarDriftExperienceState();
}

class _StarDriftExperienceState extends State<StarDriftExperience>
    with SingleTickerProviderStateMixin {
  static const List<Color> _hues = <Color>[
    Color(0xFFD4B9F5),
    Color(0xFF9DCEF5),
    Color(0xFFF6DFA7),
    Color(0xFFA9E8D8),
    Color(0xFFF5C6E0),
  ];

  final math.Random _rng = math.Random();
  final List<_ShootingStar> _stars = <_ShootingStar>[];
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _time = 0;
  bool _paused = false;
  int _released = 0;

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
    final double motion = widget.settings.reducedMotion ? 0.35 : 1.0;
    setState(() {
      _time += dt * motion;
      for (final _ShootingStar s in _stars) {
        s.age += dt;
        s.position += s.velocity * dt * motion;
      }
      _stars.removeWhere((_ShootingStar s) => s.done);
    });
  }

  void _release(TapDownDetails details, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final Offset unit = Offset(
      (details.localPosition.dx / size.width).clamp(0.0, 1.0),
      (details.localPosition.dy / size.height).clamp(0.0, 1.0),
    );
    // Drift diagonally, gently downwards, direction varies per star.
    final double dir = _rng.nextBool() ? 1 : -1;
    final Offset velocity = Offset(
      dir * (0.10 + _rng.nextDouble() * 0.10),
      0.05 + _rng.nextDouble() * 0.07,
    );
    setState(() {
      _stars.add(
        _ShootingStar(
          position: unit,
          velocity: velocity,
          hue: _hues[_rng.nextInt(_hues.length)],
        ),
      );
      if (_stars.length > 24) _stars.removeAt(0);
      _released++;
      if (_paused) _paused = false;
    });
    widget.sound.play('chime');
    novaHaptic(widget.settings);
  }

  void _reset() {
    setState(() {
      _stars.clear();
      _released = 0;
      _paused = false;
    });
    novaHaptic(widget.settings);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (BuildContext context, Widget? _) {
        final strings = widget.settings.strings;
        final info = experienceById(ExperienceId.starDrift);
        return ExperienceShell(
          info: info,
          settings: widget.settings,
          sound: widget.sound,
          footerText: '${strings.t('starsReleased')}: $_released',
          onReset: _reset,
          paused: _paused,
          onTogglePause: () {
            setState(() => _paused = !_paused);
            novaHaptic(widget.settings);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final Size size = Size(c.maxWidth, c.maxHeight);
                      return Semantics(
                        button: true,
                        label: strings.t('starsHint'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (TapDownDetails d) => _release(d, size),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: CustomPaint(
                              size: size,
                              painter: _SkyPainter(
                                stars: List<_ShootingStar>.of(_stars),
                                time: _time,
                                twinkle: !widget.settings.reducedMotion,
                                dark: Theme.of(context).brightness ==
                                    Brightness.dark,
                                accent: info.color,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.t('starsHint'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter({
    required this.stars,
    required this.time,
    required this.twinkle,
    required this.dark,
    required this.accent,
  });

  final List<_ShootingStar> stars;
  final double time;
  final bool twinkle;
  final bool dark;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    // Sky gradient: deep night in dark mode, soft dusk in light mode.
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const <Color>[Color(0xFF0B1030), Color(0xFF1B2450)]
              : const <Color>[Color(0xFFC9D4F2), Color(0xFFE8DEF7)],
        ).createShader(rect),
    );

    // Crescent moon.
    final Offset moon = Offset(size.width * 0.84, size.height * 0.14);
    canvas.drawCircle(moon, 20, Paint()..color = const Color(0xFFF6DFA7));
    canvas.drawCircle(
      moon + const Offset(9, -5),
      17,
      Paint()..color = dark ? const Color(0xFF0E1438) : const Color(0xFFD3DDF4),
    );

    // Deterministic background stars, gently twinkling.
    final math.Random rng = math.Random(42);
    for (int i = 0; i < 110; i++) {
      final Offset p = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      final double phase = rng.nextDouble() * math.pi * 2;
      final double base = 0.25 + rng.nextDouble() * 0.55;
      final double a = twinkle
          ? (base + 0.25 * math.sin(time * 1.6 + phase)).clamp(0.05, 0.95)
          : base;
      canvas.drawCircle(
        p,
        0.8 + rng.nextDouble() * 1.5,
        Paint()..color = (dark ? Colors.white : accent).withValues(alpha: a),
      );
    }

    // Shooting stars with fading trails.
    for (final _ShootingStar s in stars) {
      final Offset head = Offset(
        s.position.dx * size.width,
        s.position.dy * size.height,
      );
      final Offset tailDir = Offset(
        -s.velocity.dx * size.width,
        -s.velocity.dy * size.height,
      );
      const double tailLen = 0.55; // seconds of trail
      for (int i = 10; i >= 1; i--) {
        final double t = i / 10;
        canvas.drawCircle(
          head + tailDir * tailLen * t,
          3.2 * (1 - t) + 0.6,
          Paint()..color = s.hue.withValues(alpha: s.opacity * 0.35 * (1 - t)),
        );
      }
      canvas.drawCircle(
        head,
        9,
        Paint()..color = s.hue.withValues(alpha: s.opacity * 0.30),
      );
      canvas.drawCircle(
        head,
        3.4,
        Paint()..color = Colors.white.withValues(alpha: s.opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.time != time ||
      old.stars.length != stars.length ||
      old.dark != dark ||
      old.twinkle != twinkle;
}
