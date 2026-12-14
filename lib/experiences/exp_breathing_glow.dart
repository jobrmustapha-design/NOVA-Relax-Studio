import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

enum _Phase { inhale, hold, exhale }

/// Breathing Glow — a guided 4-4-6 cycle (inhale / hold / exhale). The
/// glowing circle grows and shrinks with the breath; a soft breath sound
/// (when sound is on) and a light haptic mark each phase change.
class BreathingGlowExperience extends StatefulWidget {
  const BreathingGlowExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<BreathingGlowExperience> createState() =>
      _BreathingGlowExperienceState();
}

class _BreathingGlowExperienceState extends State<BreathingGlowExperience>
    with SingleTickerProviderStateMixin {
  static const Map<_Phase, double> _durations = <_Phase, double>{
    _Phase.inhale: 4,
    _Phase.hold: 4,
    _Phase.exhale: 6,
  };

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  _Phase _phase = _Phase.inhale;
  double _phaseTime = 0; // seconds inside the current phase
  bool _running = false;
  bool _started = false;
  int _cycles = 0;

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

  double get _phaseDuration => _durations[_phase]!;
  double get _phaseProgress => (_phaseTime / _phaseDuration).clamp(0.0, 1.0);

  /// Circle scale: grows on inhale, rests on hold, shrinks on exhale.
  double get _scale {
    final bool reduced = widget.settings.reducedMotion;
    final double minS = reduced ? 0.72 : 0.55;
    const double maxS = 1.0;
    switch (_phase) {
      case _Phase.inhale:
        return minS +
            (maxS - minS) * Curves.easeInOut.transform(_phaseProgress);
      case _Phase.hold:
        // A barely-there pulse, removed entirely with reduced motion.
        return maxS - (reduced ? 0 : 0.015 * math.sin(_phaseTime * math.pi));
      case _Phase.exhale:
        return maxS -
            (maxS - minS) * Curves.easeInOut.transform(_phaseProgress);
    }
  }

  void _tick(Duration elapsed) {
    final double dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!_running || dt <= 0 || dt > 0.25) return;
    setState(() {
      _phaseTime += dt;
      if (_phaseTime >= _phaseDuration) {
        _phaseTime = 0;
        _advancePhase();
      }
    });
  }

  void _advancePhase() {
    switch (_phase) {
      case _Phase.inhale:
        _phase = _Phase.hold;
      case _Phase.hold:
        _phase = _Phase.exhale;
      case _Phase.exhale:
        _phase = _Phase.inhale;
        _cycles++;
    }
    // Optional breath cue: play() is a no-op when sound is disabled.
    widget.sound.play('breath');
    novaHaptic(widget.settings);
  }

  void _toggle() {
    setState(() {
      _running = !_running;
      _started = true;
    });
    if (_running) widget.sound.play('breath');
    novaHaptic(widget.settings);
  }

  void _reset() {
    setState(() {
      _phase = _Phase.inhale;
      _phaseTime = 0;
      _running = false;
      _started = false;
      _cycles = 0;
    });
    novaHaptic(widget.settings);
  }

  String _phaseLabel() {
    final strings = widget.settings.strings;
    switch (_phase) {
      case _Phase.inhale:
        return strings.t('inhale');
      case _Phase.hold:
        return strings.t('hold');
      case _Phase.exhale:
        return strings.t('exhale');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (BuildContext context, Widget? _) {
        final strings = widget.settings.strings;
        final info = experienceById(ExperienceId.breathingGlow);
        final int secondsLeft =
            (_phaseDuration - _phaseTime).ceil().clamp(1, 6);
        return ExperienceShell(
          info: info,
          settings: widget.settings,
          sound: widget.sound,
          footerText: '${strings.t('moments')}: $_cycles',
          onReset: _reset,
          paused: !_running,
          onTogglePause: _toggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final double side = math.min(c.maxWidth, c.maxHeight);
                      return Center(
                        child: Semantics(
                          button: true,
                          label: _running
                              ? strings.t('pause')
                              : strings.t('resume'),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _toggle,
                            child: SizedBox(
                              width: side,
                              height: side,
                              child: Stack(
                                alignment: Alignment.center,
                                children: <Widget>[
                                  CustomPaint(
                                    size: Size(side, side),
                                    painter: _GlowPainter(
                                      scale: _scale,
                                      progress: _phaseProgress,
                                      color: info.color,
                                      reducedMotion:
                                          widget.settings.reducedMotion,
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                        ),
                                        child: Text(
                                          _started
                                              ? _phaseLabel()
                                              : strings.t('tapToBegin'),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall,
                                        ),
                                      ),
                                      if (_started) ...<Widget>[
                                        const SizedBox(height: 4),
                                        Text(
                                          '$secondsLeft',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.t('breathHint'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _toggle,
                  icon: Icon(
                    _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    !_started
                        ? strings.t('tapToBegin')
                        : _running
                            ? strings.t('pause')
                            : strings.t('resume'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter({
    required this.scale,
    required this.progress,
    required this.color,
    required this.reducedMotion,
  });

  final double scale;
  final double progress;
  final Color color;
  final bool reducedMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height / 2);
    final double maxR = math.min(size.width, size.height) / 2 - 14;
    if (maxR <= 0) return;
    final double r = maxR * 0.78 * scale;

    // Decorative halo rings (skipped with reduced motion).
    if (!reducedMotion) {
      for (int i = 3; i >= 1; i--) {
        canvas.drawCircle(
          centre,
          r + i * 16,
          Paint()..color = color.withValues(alpha: 0.05 + 0.02 * (3 - i)),
        );
      }
    }
    canvas.drawCircle(
      centre,
      r,
      Paint()..color = color.withValues(alpha: 0.30),
    );
    canvas.drawCircle(
      centre,
      r * 0.82,
      Paint()..color = color.withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      centre + Offset(-r * 0.25, -r * 0.25),
      r * 0.35,
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    // Phase progress arc.
    final Paint arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.85);
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: maxR - 4),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      arc,
    );
    canvas.drawCircle(
      centre,
      maxR - 4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.scale != scale ||
      old.progress != progress ||
      old.color != color ||
      old.reducedMotion != reducedMotion;
}
