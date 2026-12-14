import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

class _Stone {
  const _Stone({
    required this.widthFactor,
    required this.offset,
    required this.color,
    required this.phase,
    required this.seed,
  });

  /// Relative width (1 = widest, at the base).
  final double widthFactor;

  /// Horizontal balance offset in unit space; always small, never topples.
  final double offset;
  final Color color;
  final double phase;
  final int seed;
}

/// Pebble Stack — tap the scene or the button to balance one more smooth
/// stone. The stack sways very gently (a simple simulated balance) but can
/// never collapse: this is a calm place, not a challenge.
class PebbleStackExperience extends StatefulWidget {
  const PebbleStackExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<PebbleStackExperience> createState() => _PebbleStackExperienceState();
}

class _PebbleStackExperienceState extends State<PebbleStackExperience>
    with SingleTickerProviderStateMixin {
  static const int _maxStones = 16;
  static const List<Color> _palette = <Color>[
    Color(0xFFB8A88F),
    Color(0xFF9FB4C4),
    Color(0xFFC4A69B),
    Color(0xFFA8BFA5),
    Color(0xFFC9BFD8),
    Color(0xFFE2BE91),
    Color(0xFF8FA8B8),
    Color(0xFFD8C7A8),
  ];

  final math.Random _rng = math.Random();
  final List<_Stone> _stones = <_Stone>[];
  late final Ticker _ticker;
  double _time = 0;
  Duration _last = Duration.zero;
  bool _paused = false;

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
    if (_paused || _stones.isEmpty || dt <= 0 || dt > 0.25) return;
    setState(() => _time += dt);
  }

  void _addStone() {
    if (_stones.length >= _maxStones) {
      widget.sound.play('chime');
      novaHaptic(widget.settings);
      return;
    }
    final int n = _stones.length;
    final double baseOffset = n == 0 ? 0 : _stones.last.offset;
    setState(() {
      _stones.add(
        _Stone(
          widthFactor: (1.0 - n * 0.035).clamp(0.45, 1.0),
          // Each stone settles near the one below: balanced by design.
          offset: (baseOffset + (_rng.nextDouble() - 0.5) * 0.10)
              .clamp(-0.14, 0.14),
          color: _palette[_rng.nextInt(_palette.length)],
          phase: _rng.nextDouble() * math.pi * 2,
          seed: _rng.nextInt(1 << 30),
        ),
      );
    });
    widget.sound.play('soft');
    novaHaptic(widget.settings);
  }

  void _removeStone() {
    if (_stones.isEmpty) return;
    setState(() => _stones.removeLast());
    widget.sound.play('tap');
    novaHaptic(widget.settings);
  }

  void _reset() {
    setState(() {
      _stones.clear();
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
        final info = experienceById(ExperienceId.pebbleStack);
        final bool full = _stones.length >= _maxStones;
        return ExperienceShell(
          info: info,
          settings: widget.settings,
          sound: widget.sound,
          footerText: '${strings.t('stonesPlaced')}: ${_stones.length}',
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
                    builder: (BuildContext context, BoxConstraints _) {
                      return Semantics(
                        button: true,
                        label: strings.t('addStone'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _addStone,
                          child: Stack(
                            children: <Widget>[
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _StackPainter(
                                    stones: List<_Stone>.of(_stones),
                                    time: _time,
                                    swayScale: widget.settings.reducedMotion
                                        ? 0.15
                                        : 1.0,
                                    accent: info.color,
                                    dark: Theme.of(context).brightness ==
                                        Brightness.dark,
                                  ),
                                ),
                              ),
                              if (_stones.isEmpty)
                                Center(
                                  child: Text(
                                    strings.t('tapToBegin'),
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                              if (full)
                                PositionedDirectional(
                                  top: 12,
                                  start: 16,
                                  end: 16,
                                  child: Center(
                                    child: Chip(
                                      avatar: const Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                      ),
                                      label: Text(strings.t('wellDone')),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.t('stackHint'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _stones.isEmpty ? null : _removeStone,
                        icon: const Icon(Icons.remove_rounded),
                        label: Text(
                          strings.t('removeStone'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _addStone,
                        icon: const Icon(Icons.add_rounded),
                        label: Text(
                          strings.t('addStone'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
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

class _StackPainter extends CustomPainter {
  const _StackPainter({
    required this.stones,
    required this.time,
    required this.swayScale,
    required this.accent,
    required this.dark,
  });

  final List<_Stone> stones;
  final double time;
  final double swayScale;
  final Color accent;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final double groundY = size.height - 28;
    final double centreX = size.width / 2;

    // Soft ground shadow and a calm horizon line.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centreX, groundY + 10),
        width: math.min(size.width * 0.62, 340),
        height: 26,
      ),
      Paint()..color = accent.withValues(alpha: dark ? 0.16 : 0.25),
    );
    canvas.drawLine(
      Offset(24, groundY + 12),
      Offset(size.width - 24, groundY + 12),
      Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..strokeWidth = 1.4,
    );

    if (stones.isEmpty) {
      // A single resting pebble invites the first tap.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(centreX, groundY - 14),
          width: 120,
          height: 34,
        ),
        Paint()..color = accent.withValues(alpha: 0.45),
      );
      return;
    }

    // Stone height adapts so the whole stack always fits the canvas.
    final double available = groundY - 16;
    final double stoneH =
        math.min(46.0, available / stones.length).clamp(14.0, 46.0);
    final double maxW = math.min(size.width * 0.58, 300);

    double y = groundY;
    for (int i = 0; i < stones.length; i++) {
      final _Stone s = stones[i];
      // Gentle simulated balance: higher stones sway a little more,
      // amplitude stays tiny so the stack is always serene.
      final double sway =
          math.sin(time * 1.1 + s.phase) * (1.5 + i * 0.55) * swayScale;
      final double w = maxW * s.widthFactor;
      final double cx = centreX + s.offset * maxW + sway;
      final Rect rect = Rect.fromCenter(
        center: Offset(cx, y - stoneH / 2),
        width: w,
        height: stoneH * 0.92,
      );
      canvas.drawOval(rect, Paint()..color = s.color);
      // Top highlight for a smooth, rounded feel.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - w * 0.12, rect.top + stoneH * 0.30),
          width: w * 0.55,
          height: stoneH * 0.34,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
      // A few deterministic speckles.
      final math.Random rng = math.Random(s.seed);
      final Paint speckle = Paint()
        ..color = Colors.black.withValues(alpha: 0.10);
      for (int k = 0; k < 5; k++) {
        canvas.drawCircle(
          Offset(
            cx + (rng.nextDouble() - 0.5) * w * 0.7,
            rect.center.dy + (rng.nextDouble() - 0.5) * stoneH * 0.45,
          ),
          1.6,
          speckle,
        );
      }
      y -= stoneH * 0.88; // slight overlap, like real balanced stones
    }
  }

  @override
  bool shouldRepaint(_StackPainter old) =>
      old.stones.length != stones.length ||
      old.time != time ||
      old.swayScale != swayScale ||
      old.dark != dark;
}
