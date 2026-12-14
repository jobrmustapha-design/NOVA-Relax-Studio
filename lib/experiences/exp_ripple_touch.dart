import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Ripple Touch — tap or glide on a quiet pond and watch concentric
/// ripples expand and fade. No goal, no failure, just a gentle counter.
class RippleTouchExperience extends StatefulWidget {
  const RippleTouchExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<RippleTouchExperience> createState() => _RippleTouchExperienceState();
}

class _Ripple {
  _Ripple({required this.center, required this.start, required this.color});

  /// Normalized position inside the pond (0..1 on both axes).
  final Offset center;
  DateTime start;
  final Color color;
}

class _RippleTouchExperienceState extends State<RippleTouchExperience>
    with SingleTickerProviderStateMixin {
  static const List<Color> _palette = <Color>[
    Color(0xFF76BDEB),
    Color(0xFF69DCE4),
    Color(0xFF9DAEF5),
    Color(0xFF77D8C2),
    Color(0xFFD4B9F5),
    Color(0xFFEBCB83),
  ];

  final List<_Ripple> _ripples = <_Ripple>[];
  late final Ticker _ticker;
  int _count = 0;
  int _colorIndex = 0;
  bool _paused = false;
  DateTime? _pausedAt;
  DateTime _lastSound = DateTime.fromMillisecondsSinceEpoch(0);
  Offset? _lastPanPoint;

  bool get _reduced => widget.settings.reducedMotion;

  /// How long one ripple lives before it fully fades.
  Duration get _life => _reduced
      ? const Duration(milliseconds: 4200)
      : const Duration(milliseconds: 3000);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _ticker.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _onTick(Duration _) {
    if (_paused) return;
    final now = DateTime.now();
    _ripples.removeWhere((r) => now.difference(r.start) > _life);
    if (_ripples.isEmpty) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  void _addRipple(Offset normalized, {required bool fromPan}) {
    if (_paused) return;
    final ripple = _Ripple(
      center: Offset(
        normalized.dx.clamp(0.0, 1.0),
        normalized.dy.clamp(0.0, 1.0),
      ),
      start: DateTime.now(),
      color: _palette[_colorIndex % _palette.length],
    );
    _colorIndex++;
    _ripples.add(ripple);
    if (_ripples.length > 40) _ripples.removeAt(0);
    _count++;
    if (!_ticker.isActive) _ticker.start();

    final now = DateTime.now();
    if (now.difference(_lastSound).inMilliseconds > 200) {
      _lastSound = now;
      unawaited(widget.sound.play('ripple'));
    }
    if (!fromPan) novaHaptic(widget.settings);
    setState(() {});
  }

  void _togglePause() {
    setState(() {
      _paused = !_paused;
      if (_paused) {
        _pausedAt = DateTime.now();
        _ticker.stop();
      } else {
        final pausedAt = _pausedAt;
        if (pausedAt != null) {
          final shift = DateTime.now().difference(pausedAt);
          for (final ripple in _ripples) {
            ripple.start = ripple.start.add(shift);
          }
          _pausedAt = null;
        }
        if (_ripples.isNotEmpty && !_ticker.isActive) _ticker.start();
      }
    });
    novaHaptic(widget.settings);
  }

  void _reset() {
    setState(() {
      _ripples.clear();
      _count = 0;
      _lastPanPoint = null;
    });
    _ticker.stop();
    unawaited(widget.sound.play('soft'));
    novaHaptic(widget.settings);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final info = experienceById(ExperienceId.rippleTouch);
    final theme = Theme.of(context);

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      onReset: _reset,
      paused: _paused,
      onTogglePause: _togglePause,
      footerText: '${strings.t('ripplesMade')}: $_count',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          children: [
            Text(
              strings.t('rippleHint'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              '${strings.t('ripplesMade')}: $_count',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.min(constraints.maxWidth, 560.0);
                  final size = Size(width, constraints.maxHeight);
                  return Center(
                    child: Semantics(
                      container: true,
                      button: true,
                      label: strings.t('rippleHint'),
                      onTap: () =>
                          _addRipple(const Offset(0.5, 0.5), fromPan: false),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) => _addRipple(
                          Offset(
                            details.localPosition.dx / size.width,
                            details.localPosition.dy / size.height,
                          ),
                          fromPan: false,
                        ),
                        onPanStart: (details) {
                          _lastPanPoint = details.localPosition;
                          _addRipple(
                            Offset(
                              details.localPosition.dx / size.width,
                              details.localPosition.dy / size.height,
                            ),
                            fromPan: true,
                          );
                        },
                        onPanUpdate: (details) {
                          final last = _lastPanPoint;
                          if (last != null &&
                              (details.localPosition - last).distance < 30) {
                            return;
                          }
                          _lastPanPoint = details.localPosition;
                          _addRipple(
                            Offset(
                              details.localPosition.dx / size.width,
                              details.localPosition.dy / size.height,
                            ),
                            fromPan: true,
                          );
                        },
                        onPanEnd: (_) => _lastPanPoint = null,
                        onPanCancel: () => _lastPanPoint = null,
                        child: SizedBox(
                          width: size.width,
                          height: size.height,
                          child: CustomPaint(
                            painter: _PondPainter(
                              ripples: List<_Ripple>.of(_ripples),
                              now: DateTime.now(),
                              life: _life,
                              reducedMotion: _reduced,
                              baseColor: info.color,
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
          ],
        ),
      ),
    );
  }
}

class _PondPainter extends CustomPainter {
  _PondPainter({
    required this.ripples,
    required this.now,
    required this.life,
    required this.reducedMotion,
    required this.baseColor,
    required this.isDark,
  });

  final List<_Ripple> ripples;
  final DateTime now;
  final Duration life;
  final bool reducedMotion;
  final Color baseColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(28));

    // Pond surface.
    final surfacePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          baseColor.withValues(alpha: isDark ? 0.16 : 0.20),
          baseColor.withValues(alpha: isDark ? 0.05 : 0.08),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, surfacePaint);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = baseColor.withValues(alpha: 0.35),
    );

    canvas.save();
    canvas.clipRRect(rrect);

    // Faint still-water guides around the centre.
    final centre = Offset(size.width / 2, size.height / 2);
    final guidePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = baseColor.withValues(alpha: 0.10);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
          centre, math.min(size.width, size.height) * 0.13 * i, guidePaint);
    }

    final maxRadius =
        math.min(size.width, size.height) * (reducedMotion ? 0.26 : 0.42);
    final ringCount = reducedMotion ? 2 : 3;

    for (final ripple in ripples) {
      final t =
          now.difference(ripple.start).inMilliseconds / life.inMilliseconds;
      if (t < 0 || t > 1) continue;
      final origin = Offset(
        ripple.center.dx * size.width,
        ripple.center.dy * size.height,
      );

      // Soft glow at the touch point, fading with the ripple.
      canvas.drawCircle(
        origin,
        maxRadius * 0.30 * (1 - t * 0.5),
        Paint()..color = ripple.color.withValues(alpha: 0.10 * (1 - t)),
      );
      canvas.drawCircle(
        origin,
        3.5 * (1 - t) + 1,
        Paint()..color = ripple.color.withValues(alpha: 0.75 * (1 - t)),
      );

      for (var ring = 0; ring < ringCount; ring++) {
        final ringT = (t * 1.18 - ring * 0.14).clamp(0.0, 1.0);
        if (ringT <= 0) continue;
        final eased = 1 - math.pow(1 - ringT, 3).toDouble();
        final alpha = (1 - ringT) * 0.55 / (ring + 1);
        canvas.drawCircle(
          origin,
          eased * maxRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6 - ring * 0.7
            ..color = ripple.color.withValues(alpha: alpha),
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_PondPainter _) => true;
}
