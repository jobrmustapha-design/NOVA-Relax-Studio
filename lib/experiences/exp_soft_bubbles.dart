import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Soft Bubbles — translucent bubbles drift upward, tap to pop them.
///
/// Popping plays a soft pop with haptics, bursts into tiny droplets and the
/// bubble gently respawns from below after a short pause. A calm counter
/// keeps track of pops; there is no failure state and no timer.
class SoftBubblesExperience extends StatefulWidget {
  const SoftBubblesExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<SoftBubblesExperience> createState() => _SoftBubblesExperienceState();
}

class _Bubble {
  _Bubble({
    required this.pos,
    required this.radius,
    required this.riseSpeed,
    required this.phase,
    required this.colorIndex,
  });

  Offset pos;
  final double radius;
  final double riseSpeed;
  final double phase;
  final int colorIndex;
  double age = 0;

  Offset drawPos(double time, double wobble) => Offset(
        pos.dx + math.sin(time * 1.35 + phase) * wobble,
        pos.dy,
      );
}

class _PopEffect {
  _PopEffect({required this.pos, required this.radius, required this.color});

  final Offset pos;
  final double radius;
  final Color color;
  double age = 0;
  final List<Offset> dropletDirs = <Offset>[];
}

class _SoftBubblesExperienceState extends State<SoftBubblesExperience>
    with SingleTickerProviderStateMixin {
  static const List<Color> _palette = <Color>[
    Color(0xFF9DAEF5),
    Color(0xFF69DCE4),
    Color(0xFFE6B5D7),
    Color(0xFF9DCEA4),
    Color(0xFFF2C879),
  ];

  final math.Random _random = math.Random();
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  final List<_Bubble> _bubbles = <_Bubble>[];
  final List<_PopEffect> _effects = <_PopEffect>[];
  final List<double> _pendingRespawns = <double>[];

  late final Ticker _ticker;
  Size _size = Size.zero;
  Duration _lastElapsed = Duration.zero;
  double _time = 0;
  double _speed = 1;
  bool _paused = false;
  int _popped = 0;

  bool get _reduced => widget.settings.reducedMotion;
  int get _targetCount => _reduced ? 10 : 16;
  double get _wobble => _reduced ? 2.5 : 7;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void didUpdateWidget(SoftBubblesExperience oldWidget) {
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

  _Bubble _newBubble({bool anywhere = false}) {
    final double radius = 20 + _random.nextDouble() * 36;
    final double x =
        radius + _random.nextDouble() * math.max(1.0, _size.width - radius * 2);
    final double y = anywhere
        ? _random.nextDouble() * _size.height
        : _size.height + radius + 8;
    final _Bubble bubble = _Bubble(
      pos: Offset(x, y),
      radius: radius,
      riseSpeed: 30 + _random.nextDouble() * 34 + (56 - radius) * 0.35,
      phase: _random.nextDouble() * math.pi * 2,
      colorIndex: _random.nextInt(_palette.length),
    );
    if (anywhere) bubble.age = 2; // already fully faded in
    return bubble;
  }

  void _ensureSize(Size size) {
    if (size == _size || size.isEmpty) return;
    final Size old = _size;
    _size = size;
    if (old.isEmpty) {
      for (int i = 0; i < _targetCount; i++) {
        _bubbles.add(_newBubble(anywhere: true));
      }
    } else {
      final double sx = size.width / old.width;
      final double sy = size.height / old.height;
      for (final _Bubble b in _bubbles) {
        b.pos = Offset(b.pos.dx * sx, b.pos.dy * sy);
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (_size.isEmpty) return;
    double dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt <= 0) return;
    dt = math.min(dt, 0.05);
    final double motion = _speed * (_reduced ? 0.35 : 1.0);
    _time += dt * (_reduced ? 0.5 : 1.0);

    // Gentle respawns after a pop.
    for (int i = _pendingRespawns.length - 1; i >= 0; i--) {
      _pendingRespawns[i] -= dt;
      if (_pendingRespawns[i] <= 0) {
        _pendingRespawns.removeAt(i);
        if (_bubbles.length < _targetCount + 4) {
          _bubbles.add(_newBubble());
        }
      }
    }
    // Top up if reduced-motion was switched off, trim if switched on.
    if (_bubbles.length + _pendingRespawns.length < _targetCount) {
      _pendingRespawns.add(0.4 + _random.nextDouble() * 0.8);
    }

    for (final _Bubble b in _bubbles) {
      b.age += dt;
      b.pos = Offset(b.pos.dx, b.pos.dy - b.riseSpeed * motion * dt);
      if (b.pos.dy < -b.radius - 10) {
        // Drifted away: quietly re-enter from below.
        final _Bubble fresh = _newBubble();
        b.pos = fresh.pos;
        b.age = 0;
      }
    }

    for (final _PopEffect e in _effects) {
      e.age += dt;
    }
    _effects.removeWhere((_PopEffect e) => e.age > 0.75);

    _repaint.value++;
  }

  void _popAt(Offset local) {
    // The smallest bubble under the finger wins: it is drawn on top.
    _Bubble? hit;
    for (final _Bubble b in _bubbles) {
      final Offset center = b.drawPos(_time, _wobble);
      if ((local - center).distance <= b.radius + 8 &&
          (hit == null || b.radius < hit.radius)) {
        hit = b;
      }
    }

    if (hit == null) {
      // A miss still makes a tiny ripple so every touch feels answered.
      final _PopEffect ripple = _PopEffect(
        pos: local,
        radius: 16,
        color: _palette.first,
      );
      _effects.add(ripple);
      unawaited(widget.sound.play('soft'));
      novaHaptic(widget.settings);
      return;
    }

    final _Bubble bubble = hit;
    final _PopEffect effect = _PopEffect(
      pos: bubble.drawPos(_time, _wobble),
      radius: bubble.radius,
      color: _palette[bubble.colorIndex % _palette.length],
    );
    final int droplets = _reduced ? 5 : 10;
    for (int i = 0; i < droplets; i++) {
      final double angle =
          (i / droplets) * math.pi * 2 + _random.nextDouble() * 0.5;
      effect.dropletDirs.add(Offset(math.cos(angle), math.sin(angle)));
    }
    _effects.add(effect);
    setState(() {
      _bubbles.remove(bubble);
      _popped++;
    });
    _pendingRespawns.add(0.7 + _random.nextDouble() * 0.9);
    unawaited(widget.sound.play('pop'));
    novaHaptic(widget.settings, strong: true);
  }

  void _reset() {
    setState(() {
      _bubbles.clear();
      _effects.clear();
      _pendingRespawns.clear();
      _popped = 0;
      if (!_size.isEmpty) {
        for (int i = 0; i < _targetCount; i++) {
          _bubbles.add(_newBubble(anywhere: true));
        }
      }
    });
    _repaint.value++;
    unawaited(widget.sound.play('soft'));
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
    final ExperienceInfo info = experienceById(ExperienceId.softBubbles);
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      footerText: '${strings.t('bubblesPopped')}: $_popped',
      onReset: _reset,
      paused: _paused,
      onTogglePause: _togglePause,
      // Hint and controls sit outside the clipped play area (above and
      // below it), so bubbles can never drift over any text.
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),
                child: Text(
                  strings.t('bubblesHint'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ),
          ),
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
                          onTapDown: _paused
                              ? null
                              : (TapDownDetails details) =>
                                  _popAt(details.localPosition),
                          child: CustomPaint(
                            size: size,
                            painter: _BubblesPainter(
                              repaint: _repaint,
                              bubbles: _bubbles,
                              effects: _effects,
                              palette: _palette,
                              time: () => _time,
                              wobble: _wobble,
                              dark: dark,
                              reduced: _reduced,
                            ),
                          ),
                        ),
                        if (_paused)
                          IgnorePointer(
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface
                                      .withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.pause_rounded,
                                      size: 20,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      strings.t('pause'),
                                      style: theme.textTheme.titleSmall,
                                    ),
                                  ],
                                ),
                              ),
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
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.speed_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      strings.t('speed'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _speed,
                      min: 0.4,
                      max: 2,
                      divisions: 16,
                      semanticFormatterCallback: (double v) =>
                          '${strings.t('speed')} '
                          '${v.toStringAsFixed(1)}',
                      onChanged: (double v) => setState(() => _speed = v),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.bubble_chart_rounded,
                          size: 16,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$_popped',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BubblesPainter extends CustomPainter {
  _BubblesPainter({
    required Listenable repaint,
    required this.bubbles,
    required this.effects,
    required this.palette,
    required this.time,
    required this.wobble,
    required this.dark,
    required this.reduced,
  }) : super(repaint: repaint);

  final List<_Bubble> bubbles;
  final List<_PopEffect> effects;
  final List<Color> palette;
  final double Function() time;
  final double wobble;
  final bool dark;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark
            ? const <Color>[Color(0xFF101A38), Color(0xFF1B2A52)]
            : const <Color>[Color(0xFFE3E9FB), Color(0xFFC9D8F6)],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    // Faint ambient sparkles (skipped with reduced motion).
    if (!reduced) {
      final math.Random seeded = math.Random(7);
      final double t = time();
      for (int i = 0; i < 36; i++) {
        final double x = seeded.nextDouble() * size.width;
        final double baseY = seeded.nextDouble() * size.height;
        final double twinkle = 0.5 + 0.5 * math.sin(t * 1.6 + i * 1.37);
        canvas.drawCircle(
          Offset(x, baseY),
          1.1 + seeded.nextDouble() * 1.4,
          Paint()
            ..color =
                Colors.white.withValues(alpha: (dark ? 0.28 : 0.45) * twinkle),
        );
      }
    }

    final double t = time();
    // Largest bubbles first so small ones stay tappable on top.
    final List<_Bubble> sorted = List<_Bubble>.of(bubbles)
      ..sort((_Bubble a, _Bubble b) => b.radius.compareTo(a.radius));
    for (final _Bubble b in sorted) {
      final Offset center = b.drawPos(t, wobble);
      final double fadeIn = (b.age / 0.9).clamp(0.0, 1.0).toDouble();
      final Color color = palette[b.colorIndex % palette.length];
      final Rect bubbleRect = Rect.fromCircle(center: center, radius: b.radius);

      canvas.drawCircle(
        center,
        b.radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            radius: 1.05,
            colors: <Color>[
              Colors.white.withValues(alpha: 0.34 * fadeIn),
              color.withValues(alpha: 0.20 * fadeIn),
              color.withValues(alpha: 0.38 * fadeIn),
            ],
            stops: const <double>[0, 0.55, 1],
          ).createShader(bubbleRect),
      );
      canvas.drawCircle(
        center,
        b.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Color.lerp(color, Colors.white, 0.45)!
              .withValues(alpha: 0.75 * fadeIn),
      );
      // Glossy highlight, upper start side.
      canvas.save();
      canvas.translate(
        center.dx - b.radius * 0.38,
        center.dy - b.radius * 0.44,
      );
      canvas.rotate(-0.6);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: b.radius * 0.52,
          height: b.radius * 0.26,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.65 * fadeIn),
      );
      canvas.restore();
      // Small secondary reflection.
      canvas.drawCircle(
        Offset(center.dx + b.radius * 0.42, center.dy + b.radius * 0.48),
        b.radius * 0.10,
        Paint()..color = Colors.white.withValues(alpha: 0.35 * fadeIn),
      );
    }

    // Pop rings and droplets.
    for (final _PopEffect e in effects) {
      final double progress = (e.age / 0.75).clamp(0.0, 1.0).toDouble();
      final double eased = 1 - math.pow(1 - progress, 2).toDouble();
      canvas.drawCircle(
        e.pos,
        e.radius * (0.55 + 0.85 * eased),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * (1 - progress) + 0.4
          ..color = Color.lerp(e.color, Colors.white, 0.4)!
              .withValues(alpha: 0.8 * (1 - progress)),
      );
      for (final Offset dir in e.dropletDirs) {
        final Offset p = e.pos +
            dir * (e.radius * (0.5 + 1.15 * eased)) +
            Offset(0, 26 * progress * progress);
        canvas.drawCircle(
          p,
          (3.2 * (1 - progress) + 0.6),
          Paint()..color = e.color.withValues(alpha: 0.85 * (1 - progress)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BubblesPainter oldDelegate) => true;
}
