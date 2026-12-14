import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Liquid Flow — luminous particles and currents that follow the finger.
///
/// Ambient particles drift along a slow sinusoidal flow field. Dragging
/// injects new particles with the finger's velocity and leaves a glowing
/// trail that fades away. Tapping sends a gentle ripple. No goal, no timer.
class LiquidFlowExperience extends StatefulWidget {
  const LiquidFlowExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<LiquidFlowExperience> createState() => _LiquidFlowExperienceState();
}

class _Particle {
  _Particle({
    required this.pos,
    required this.vel,
    required this.life,
    required this.maxLife,
    required this.radius,
    required this.colorIndex,
  });

  Offset pos;
  Offset vel;
  double life;
  final double maxLife;
  final double radius;
  final int colorIndex;
}

class _TrailPoint {
  _TrailPoint(this.pos, this.strokeId);

  final Offset pos;
  final int strokeId;
  double age = 0;
}

class _Ripple {
  _Ripple(this.pos);

  final Offset pos;
  double age = 0;
}

class _LiquidFlowExperienceState extends State<LiquidFlowExperience>
    with SingleTickerProviderStateMixin {
  static const List<Color> _palette = <Color>[
    Color(0xFF69DCE4),
    Color(0xFF7DE8C3),
    Color(0xFF9DAEF5),
    Color(0xFFF2C879),
    Color(0xFFE6B5D7),
  ];

  final math.Random _random = math.Random();
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  final List<_Particle> _particles = <_Particle>[];
  final List<_TrailPoint> _trail = <_TrailPoint>[];
  final List<_Ripple> _ripples = <_Ripple>[];

  late final Ticker _ticker;
  Size _size = Size.zero;
  Duration _lastElapsed = Duration.zero;
  double _time = 0;
  double _spawnAccumulator = 0;
  double _speed = 1;
  double _trailSeconds = 1.6;
  bool _paused = false;
  int _strokeId = 0;
  Offset? _lastFinger;
  DateTime _lastSoundAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _reduced => widget.settings.reducedMotion;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void didUpdateWidget(LiquidFlowExperience oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      oldWidget.settings.removeListener(_onSettingsChanged);
      widget.settings.addListener(_onSettingsChanged);
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _syncTicker() {
    if (_paused && _ticker.isActive) {
      _ticker.stop();
    } else if (!_paused && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _ensureSize(Size size) {
    if (size == _size || size.isEmpty) return;
    final bool first = _size.isEmpty;
    _size = size;
    if (first) {
      final int seedCount = _reduced ? 40 : 90;
      for (int i = 0; i < seedCount; i++) {
        _particles.add(_ambientParticle(anywhere: true));
      }
    } else {
      for (final _Particle p in _particles) {
        p.pos = Offset(
          p.pos.dx.clamp(0.0, size.width).toDouble(),
          p.pos.dy.clamp(0.0, size.height).toDouble(),
        );
      }
    }
  }

  _Particle _ambientParticle({bool anywhere = false}) {
    final Offset pos = anywhere
        ? Offset(
            _random.nextDouble() * _size.width,
            _random.nextDouble() * _size.height,
          )
        : Offset(
            _random.nextDouble() * _size.width,
            _size.height + 12,
          );
    final double life = 3 + _random.nextDouble() * 4;
    return _Particle(
      pos: pos,
      vel: Offset((_random.nextDouble() - 0.5) * 18, -14),
      life: life,
      maxLife: life,
      radius: 1.6 + _random.nextDouble() * 3.4,
      colorIndex: _random.nextInt(_palette.length),
    );
  }

  Offset _flowAt(Offset pos) {
    final double angle = math.sin(pos.dx * 0.008 + _time * 0.35) +
        math.cos(pos.dy * 0.010 - _time * 0.27);
    return Offset(math.cos(angle), math.sin(angle) - 0.35);
  }

  void _onTick(Duration elapsed) {
    if (_size.isEmpty) return;
    double dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt <= 0) return;
    dt = math.min(dt, 0.05);
    final double motion = _speed * (_reduced ? 0.35 : 1.0);
    _time += dt * motion;

    // Ambient currents keep the surface alive without any input.
    _spawnAccumulator += dt * (_reduced ? 3 : 13) * _speed;
    while (_spawnAccumulator >= 1) {
      _spawnAccumulator -= 1;
      _particles.add(_ambientParticle());
    }

    for (final _Particle p in _particles) {
      final Offset flow = _flowAt(p.pos);
      p.vel += flow * (26 * motion * dt);
      p.vel *= math.pow(0.55, dt).toDouble(); // gentle damping
      p.pos += p.vel * dt * motion;
      p.life -= dt;
      // Soft wrap so currents feel endless.
      if (p.pos.dx < -16) p.pos = Offset(_size.width + 16, p.pos.dy);
      if (p.pos.dx > _size.width + 16) p.pos = Offset(-16, p.pos.dy);
      if (p.pos.dy < -16) p.pos = Offset(p.pos.dx, _size.height + 16);
      if (p.pos.dy > _size.height + 16) p.pos = Offset(p.pos.dx, -16);
    }
    _particles.removeWhere((_Particle p) => p.life <= 0);
    final int cap = _reduced ? 150 : 300;
    if (_particles.length > cap) {
      _particles.removeRange(0, _particles.length - cap);
    }

    for (final _TrailPoint t in _trail) {
      t.age += dt;
    }
    _trail.removeWhere((_TrailPoint t) => t.age > _trailSeconds);

    for (final _Ripple r in _ripples) {
      r.age += dt;
    }
    _ripples.removeWhere((_Ripple r) => r.age > 1.1);

    _repaint.value++;
  }

  void _playSoft(String name, {Duration throttle = Duration.zero}) {
    final DateTime now = DateTime.now();
    if (now.difference(_lastSoundAt) < throttle) return;
    _lastSoundAt = now;
    unawaited(widget.sound.play(name));
  }

  void _spawnFromFinger(Offset from, Offset to) {
    final Offset delta = to - from;
    final int count = _reduced ? 2 : 4;
    for (int i = 0; i < count; i++) {
      final double t = count == 1 ? 1 : i / (count - 1);
      final Offset jitter = Offset(
        (_random.nextDouble() - 0.5) * 14,
        (_random.nextDouble() - 0.5) * 14,
      );
      final double life = 1.6 + _random.nextDouble() * 1.8;
      _particles.add(
        _Particle(
          pos: Offset.lerp(from, to, t)! + jitter,
          vel: delta * 2.4 +
              Offset(
                (_random.nextDouble() - 0.5) * 36,
                (_random.nextDouble() - 0.5) * 36,
              ),
          life: life,
          maxLife: life,
          radius: 1.8 + _random.nextDouble() * 3.8,
          colorIndex: _random.nextInt(_palette.length),
        ),
      );
    }
  }

  void _onPanDown(DragDownDetails details) {
    // Fires for taps too, so a simple touch already answers with a ripple.
    _ripples.add(_Ripple(details.localPosition));
    _spawnFromFinger(details.localPosition, details.localPosition);
    _playSoft('ripple', throttle: const Duration(milliseconds: 250));
    novaHaptic(widget.settings);
  }

  void _onPanStart(DragStartDetails details) {
    _strokeId++;
    _lastFinger = details.localPosition;
    _trail.add(_TrailPoint(details.localPosition, _strokeId));
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final Offset pos = details.localPosition;
    final Offset from = _lastFinger ?? pos;
    if ((pos - from).distance < 3) return;
    _trail.add(_TrailPoint(pos, _strokeId));
    if (_trail.length > 420) {
      _trail.removeRange(0, _trail.length - 420);
    }
    _spawnFromFinger(from, pos);
    _lastFinger = pos;
    _playSoft('soft', throttle: const Duration(milliseconds: 600));
  }

  void _onPanEnd(DragEndDetails details) {
    _lastFinger = null;
  }

  void _reset() {
    setState(() {
      _particles.clear();
      _trail.clear();
      _ripples.clear();
      if (!_size.isEmpty) {
        final int seedCount = _reduced ? 40 : 90;
        for (int i = 0; i < seedCount; i++) {
          _particles.add(_ambientParticle(anywhere: true));
        }
      }
    });
    _repaint.value++;
    _playSoft('soft');
    novaHaptic(widget.settings);
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _syncTicker();
    novaHaptic(widget.settings);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final ExperienceInfo info = experienceById(ExperienceId.liquidFlow);
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      footerText: strings.t('flowHint'),
      onReset: _reset,
      paused: _paused,
      onTogglePause: _togglePause,
      // The play area is inset and clipped below the shell header and the
      // controls live underneath it, so particles and trails can never
      // drift over the title, description, footer or slider labels.
      child: Column(
        children: <Widget>[
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double width =
                      constraints.hasBoundedWidth ? constraints.maxWidth : 328;
                  final double height = constraints.hasBoundedHeight
                      ? constraints.maxHeight
                      : 420;
                  final Size size = Size(width, height);
                  _ensureSize(size);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanDown: _paused ? null : _onPanDown,
                          onPanStart: _paused ? null : _onPanStart,
                          onPanUpdate: _paused ? null : _onPanUpdate,
                          onPanEnd: _paused ? null : _onPanEnd,
                          child: CustomPaint(
                            size: size,
                            painter: _LiquidPainter(
                              repaint: _repaint,
                              particles: _particles,
                              trail: _trail,
                              ripples: _ripples,
                              palette: _palette,
                              trailSeconds: _trailSeconds,
                              time: () => _time,
                              dark: dark,
                              accent: info.color,
                            ),
                          ),
                        ),
                        if (_paused)
                          IgnorePointer(
                            child: Center(
                              child: _PausePill(label: strings.t('pause')),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _ControlsPanel(
              speedLabel: strings.t('speed'),
              trailLabel: strings.t('trail'),
              speed: _speed,
              trail: _trailSeconds,
              onSpeedChanged: (double v) => setState(() => _speed = v),
              onTrailChanged: (double v) => setState(() => _trailSeconds = v),
            ),
          ),
        ],
      ),
    );
  }
}

class _PausePill extends StatelessWidget {
  const _PausePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.pause_rounded, size: 20, color: scheme.onSurface),
          const SizedBox(width: 8),
          Text(label, style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
    );
  }
}

class _ControlsPanel extends StatelessWidget {
  const _ControlsPanel({
    required this.speedLabel,
    required this.trailLabel,
    required this.speed,
    required this.trail,
    required this.onSpeedChanged,
    required this.onTrailChanged,
  });

  final String speedLabel;
  final String trailLabel;
  final double speed;
  final double trail;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<double> onTrailChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _LabeledSlider(
              icon: Icons.speed_rounded,
              label: speedLabel,
              value: speed,
              min: 0.4,
              max: 2,
              onChanged: onSpeedChanged,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _LabeledSlider(
              icon: Icons.gesture_rounded,
              label: trailLabel,
              value: trail,
              min: 0.6,
              max: 3,
              onChanged: onTrailChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: 16,
          semanticFormatterCallback: (double v) =>
              '$label ${v.toStringAsFixed(1)}',
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _LiquidPainter extends CustomPainter {
  _LiquidPainter({
    required Listenable repaint,
    required this.particles,
    required this.trail,
    required this.ripples,
    required this.palette,
    required this.trailSeconds,
    required this.time,
    required this.dark,
    required this.accent,
  }) : super(repaint: repaint);

  final List<_Particle> particles;
  final List<_TrailPoint> trail;
  final List<_Ripple> ripples;
  final List<Color> palette;
  final double trailSeconds;
  final double Function() time;
  final bool dark;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark
            ? const <Color>[Color(0xFF07182B), Color(0xFF0A2E3F)]
            : const <Color>[Color(0xFFDFF6F7), Color(0xFFBFE9F2)],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    // Slow breathing glow orbs behind the currents.
    final double t = time();
    for (int i = 0; i < 3; i++) {
      final Offset center = Offset(
        size.width * (0.22 + 0.28 * i) + math.sin(t * 0.22 + i * 2.1) * 18,
        size.height * (0.28 + 0.2 * i) + math.cos(t * 0.18 + i * 1.7) * 14,
      );
      final double radius = size.shortestSide * (0.34 - i * 0.05);
      final Paint orb = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            palette[i % palette.length].withValues(alpha: dark ? 0.16 : 0.20),
            palette[i % palette.length].withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, orb);
    }

    // Fading finger trail: wide soft glow under a bright core.
    for (int i = 1; i < trail.length; i++) {
      final _TrailPoint a = trail[i - 1];
      final _TrailPoint b = trail[i];
      if (a.strokeId != b.strokeId) continue;
      if ((b.pos - a.pos).distance > 90) continue;
      final double fade =
          (1 - (b.age / trailSeconds)).clamp(0.0, 1.0).toDouble();
      if (fade <= 0) continue;
      final Paint glow = Paint()
        ..color = accent.withValues(alpha: 0.20 * fade)
        ..strokeWidth = 16 * fade + 2
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawLine(a.pos, b.pos, glow);
      final Paint core = Paint()
        ..color = Color.lerp(accent, Colors.white, 0.45)!
            .withValues(alpha: 0.65 * fade)
        ..strokeWidth = 3.5 * fade + 0.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a.pos, b.pos, core);
    }

    // Ripples from taps.
    for (final _Ripple r in ripples) {
      final double progress = (r.age / 1.1).clamp(0.0, 1.0).toDouble();
      final Paint ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * (1 - progress) + 0.4
        ..color = accent.withValues(alpha: 0.55 * (1 - progress));
      canvas.drawCircle(r.pos, 14 + 86 * progress, ring);
      canvas.drawCircle(
        r.pos,
        6 + 44 * progress,
        ring..color = accent.withValues(alpha: 0.35 * (1 - progress)),
      );
    }

    // Luminous particles with a soft halo.
    for (final _Particle p in particles) {
      final double lifeFade = (p.life / p.maxLife).clamp(0.0, 1.0).toDouble();
      final double alpha = math.min(1.0, lifeFade * 2.2);
      final Color color = palette[p.colorIndex % palette.length];
      final Paint halo = Paint()
        ..color = color.withValues(alpha: 0.20 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(p.pos, p.radius * 2.4, halo);
      final Paint dot = Paint()
        ..color = Color.lerp(color, Colors.white, 0.35)!
            .withValues(alpha: 0.9 * alpha);
      canvas.drawCircle(p.pos, p.radius, dot);
    }
  }

  @override
  bool shouldRepaint(_LiquidPainter oldDelegate) => true;
}
