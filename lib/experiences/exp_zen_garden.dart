import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Zen Garden — rake soft grooves into the sand and place smooth stones.
///
/// Dragging rakes a groove. A long press on empty sand places a stone that
/// can be dragged into position; a long press on a stone picks it up. The
/// stones mode turns simple taps into stone placement. Double-tapping a
/// stone removes it. Everything is stored in normalized coordinates so the
/// garden survives rotation and resizing.
class ZenGardenExperience extends StatefulWidget {
  const ZenGardenExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<ZenGardenExperience> createState() => _ZenGardenExperienceState();
}

class _Stone {
  _Stone({
    required this.pos,
    required this.radiusFactor,
    required this.angle,
    required this.shade,
  });

  /// Normalized position (0..1) inside the garden.
  Offset pos;

  /// Radius as a fraction of the garden's shortest side.
  final double radiusFactor;
  final double angle;
  final int shade;
}

class _Groove {
  _Groove(this.points);

  /// Normalized points.
  final List<Offset> points;
}

class _ZenGardenExperienceState extends State<ZenGardenExperience> {
  static const int _maxStones = 24;
  static const int _maxGroovePoints = 2400;

  final math.Random _random = math.Random();
  final List<_Groove> _grooves = <_Groove>[];
  final List<_Stone> _stones = <_Stone>[];
  final List<Offset> _speckles = <Offset>[];
  final List<double> _speckleSeeds = <double>[];

  bool _stoneMode = false;
  _Stone? _draggedStone;
  _Groove? _currentGroove;
  Size _gardenSize = Size.zero;
  DateTime _lastRakeSoundAt = DateTime.fromMillisecondsSinceEpoch(0);
  Offset? _doubleTapPos;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettingsChanged);
    final math.Random seeded = math.Random(42);
    for (int i = 0; i < 320; i++) {
      _speckles.add(Offset(seeded.nextDouble(), seeded.nextDouble()));
      _speckleSeeds.add(seeded.nextDouble());
    }
    _seedStones();
  }

  @override
  void didUpdateWidget(ZenGardenExperience oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      oldWidget.settings.removeListener(_onSettingsChanged);
      widget.settings.addListener(_onSettingsChanged);
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _seedStones() {
    _stones
      ..clear()
      ..addAll(<_Stone>[
        _Stone(
          pos: const Offset(0.30, 0.34),
          radiusFactor: 0.085,
          angle: -0.4,
          shade: 0,
        ),
        _Stone(
          pos: const Offset(0.66, 0.55),
          radiusFactor: 0.065,
          angle: 0.5,
          shade: 1,
        ),
        _Stone(
          pos: const Offset(0.45, 0.74),
          radiusFactor: 0.052,
          angle: 0.15,
          shade: 2,
        ),
      ]);
  }

  Offset _normalize(Offset local) {
    if (_gardenSize.isEmpty) return Offset.zero;
    return Offset(
      (local.dx / _gardenSize.width).clamp(0.0, 1.0).toDouble(),
      (local.dy / _gardenSize.height).clamp(0.0, 1.0).toDouble(),
    );
  }

  Offset _denormalize(Offset normalized) => Offset(
        normalized.dx * _gardenSize.width,
        normalized.dy * _gardenSize.height,
      );

  _Stone? _stoneAt(Offset local) {
    if (_gardenSize.isEmpty) return null;
    final double shortest = _gardenSize.shortestSide;
    for (int i = _stones.length - 1; i >= 0; i--) {
      final _Stone stone = _stones[i];
      final double radius = stone.radiusFactor * shortest;
      if ((local - _denormalize(stone.pos)).distance <= radius * 1.25) {
        return stone;
      }
    }
    return null;
  }

  void _play(String name) {
    unawaited(widget.sound.play(name));
  }

  _Stone? _addStoneAt(Offset normalized) {
    if (_stones.length >= _maxStones) return null;
    final _Stone stone = _Stone(
      pos: Offset(
        normalized.dx.clamp(0.06, 0.94).toDouble(),
        normalized.dy.clamp(0.06, 0.94).toDouble(),
      ),
      radiusFactor: 0.048 + _random.nextDouble() * 0.034,
      angle: (_random.nextDouble() - 0.5) * 1.4,
      shade: _random.nextInt(3),
    );
    setState(() => _stones.add(stone));
    _play('tap');
    novaHaptic(widget.settings);
    return stone;
  }

  void _removeStone(_Stone stone) {
    setState(() => _stones.remove(stone));
    _play('soft');
    novaHaptic(widget.settings);
  }

  void _moveStone(_Stone stone, Offset local) {
    setState(() {
      final Offset n = _normalize(local);
      stone.pos = Offset(
        n.dx.clamp(0.05, 0.95).toDouble(),
        n.dy.clamp(0.05, 0.95).toDouble(),
      );
    });
  }

  void _rakeTo(Offset local) {
    final _Groove? groove = _currentGroove;
    if (groove == null || _gardenSize.isEmpty) return;
    final Offset n = _normalize(local);
    if (groove.points.isNotEmpty) {
      final double minStep = 6 / _gardenSize.shortestSide;
      if ((n - groove.points.last).distance < minStep) return;
    }
    final int totalPoints =
        _grooves.fold<int>(0, (int sum, _Groove g) => sum + g.points.length);
    if (totalPoints >= _maxGroovePoints) return;
    setState(() => groove.points.add(n));
    final DateTime now = DateTime.now();
    if (now.difference(_lastRakeSoundAt) > const Duration(milliseconds: 220)) {
      _lastRakeSoundAt = now;
      _play('soft');
    }
  }

  void _onPanStart(DragStartDetails details) {
    final _Stone? stone = _stoneAt(details.localPosition);
    if (stone != null) {
      _draggedStone = stone;
      novaHaptic(widget.settings);
      return;
    }
    if (_stoneMode) return;
    _currentGroove = _Groove(<Offset>[_normalize(details.localPosition)]);
    setState(() => _grooves.add(_currentGroove!));
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final _Stone? stone = _draggedStone;
    if (stone != null) {
      _moveStone(stone, details.localPosition);
    } else if (!_stoneMode) {
      _rakeTo(details.localPosition);
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (_draggedStone != null) {
      _play('soft');
      novaHaptic(widget.settings);
    }
    _draggedStone = null;
    _currentGroove = null;
  }

  void _onTapDown(TapDownDetails details) {
    if (!_stoneMode) return;
    if (_stoneAt(details.localPosition) != null) return;
    _addStoneAt(_normalize(details.localPosition));
  }

  void _onLongPressStart(LongPressStartDetails details) {
    final _Stone? existing = _stoneAt(details.localPosition);
    if (existing != null) {
      _draggedStone = existing;
      novaHaptic(widget.settings, strong: true);
      return;
    }
    _draggedStone = _addStoneAt(_normalize(details.localPosition));
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final _Stone? stone = _draggedStone;
    if (stone != null) _moveStone(stone, details.localPosition);
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_draggedStone != null) _play('soft');
    _draggedStone = null;
  }

  void _reset() {
    setState(() {
      _grooves.clear();
      _currentGroove = null;
      _draggedStone = null;
      _seedStones();
    });
    _play('soft');
    novaHaptic(widget.settings);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final ExperienceInfo info = experienceById(ExperienceId.zenGarden);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final ThemeData theme = Theme.of(context);

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      footerText: '${strings.t('stonesPlaced')}: ${_stones.length}',
      onReset: _reset,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width =
              constraints.hasBoundedWidth ? constraints.maxWidth : 360;
          final double height =
              constraints.hasBoundedHeight ? constraints.maxHeight : 560;
          return SizedBox(
            width: width,
            height: height,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints inner) {
                        _gardenSize = Size(inner.maxWidth, inner.maxHeight);
                        return Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: _onPanStart,
                                onPanUpdate: _onPanUpdate,
                                onPanEnd: _onPanEnd,
                                onTapDown: _onTapDown,
                                onLongPressStart: _onLongPressStart,
                                onLongPressMoveUpdate: _onLongPressMoveUpdate,
                                onLongPressEnd: _onLongPressEnd,
                                onDoubleTapDown: (TapDownDetails details) =>
                                    _doubleTapPos = details.localPosition,
                                onDoubleTap: () {
                                  final Offset? pos = _doubleTapPos;
                                  if (pos == null) return;
                                  final _Stone? stone = _stoneAt(pos);
                                  if (stone != null) _removeStone(stone);
                                },
                                child: CustomPaint(
                                  size: _gardenSize,
                                  painter: _GardenPainter(
                                    grooves: _grooves,
                                    stones: _stones,
                                    speckles: _speckles,
                                    speckleSeeds: _speckleSeeds,
                                    dark: dark,
                                    accent: info.color,
                                    lifted: _draggedStone,
                                  ),
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              top: 12,
                              start: 12,
                              end: 12,
                              child: IgnorePointer(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.surface
                                          .withValues(alpha: 0.78),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      strings.t('gardenHint'),
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelMedium,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      _GardenChip(
                        icon: Icons.spa_rounded,
                        label: strings.t('stones'),
                        selected: _stoneMode,
                        onTap: () {
                          setState(() => _stoneMode = !_stoneMode);
                          _play('tap');
                          novaHaptic(widget.settings);
                        },
                      ),
                      _GardenChip(
                        icon: Icons.add_circle_outline_rounded,
                        label: strings.t('addStone'),
                        selected: false,
                        onTap: _stones.length >= _maxStones
                            ? null
                            : () => _addStoneAt(
                                  Offset(
                                    0.25 + _random.nextDouble() * 0.5,
                                    0.25 + _random.nextDouble() * 0.5,
                                  ),
                                ),
                      ),
                      _GardenChip(
                        icon: Icons.remove_circle_outline_rounded,
                        label: strings.t('removeStone'),
                        selected: false,
                        onTap: _stones.isEmpty
                            ? null
                            : () => _removeStone(_stones.last),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GardenChip extends StatelessWidget {
  const _GardenChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: Material(
        color: selected
            ? scheme.primaryContainer
            : scheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  icon,
                  size: 18,
                  color: enabled
                      ? (selected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface)
                      : scheme.onSurface.withValues(alpha: 0.35),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: enabled
                        ? (selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface)
                        : scheme.onSurface.withValues(alpha: 0.35),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GardenPainter extends CustomPainter {
  _GardenPainter({
    required this.grooves,
    required this.stones,
    required this.speckles,
    required this.speckleSeeds,
    required this.dark,
    required this.accent,
    required this.lifted,
  });

  final List<_Groove> grooves;
  final List<_Stone> stones;
  final List<Offset> speckles;
  final List<double> speckleSeeds;
  final bool dark;
  final Color accent;
  final _Stone? lifted;

  static const List<List<Color>> _stoneShades = <List<Color>>[
    <Color>[Color(0xFFD8DEE6), Color(0xFF8B96A5), Color(0xFF5D6878)],
    <Color>[Color(0xFFE6DCCB), Color(0xFFB3A58C), Color(0xFF7E7260)],
    <Color>[Color(0xFFCFE0D8), Color(0xFF8FA99B), Color(0xFF5F7A6D)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const <Color>[Color(0xFF2A3348), Color(0xFF1C2438)]
            : const <Color>[Color(0xFFF3E8D2), Color(0xFFE7D7B8)],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    // Faint pre-raked lines so the sand reads as a garden immediately.
    final Paint rakeLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = (dark ? Colors.white : const Color(0xFFB49B6E))
          .withValues(alpha: dark ? 0.045 : 0.16);
    for (double y = 22; y < size.height; y += 30) {
      final Path path = Path()..moveTo(0, y);
      for (double x = 0; x <= size.width; x += 24) {
        path.lineTo(x, y + math.sin(x * 0.02 + y) * 2.2);
      }
      canvas.drawPath(path, rakeLine);
    }

    // Sand grain.
    for (int i = 0; i < speckles.length; i++) {
      final Offset p = Offset(
        speckles[i].dx * size.width,
        speckles[i].dy * size.height,
      );
      final double seed = speckleSeeds[i];
      final Paint grain = Paint()
        ..color = (seed > 0.5
                ? (dark ? Colors.white : const Color(0xFF8A734C))
                : (dark ? Colors.black : Colors.white))
            .withValues(alpha: dark ? 0.10 : 0.20);
      canvas.drawCircle(p, 0.8 + seed * 1.3, grain);
    }

    // User grooves: dark furrow with a lit ridge beside it.
    final double grooveWidth =
        (size.shortestSide * 0.026).clamp(7.0, 16.0).toDouble();
    for (final _Groove groove in grooves) {
      if (groove.points.isEmpty) continue;
      final List<Offset> pts = groove.points
          .map((Offset n) => Offset(n.dx * size.width, n.dy * size.height))
          .toList();
      if (pts.length == 1) {
        canvas.drawCircle(
          pts.first,
          grooveWidth / 2,
          Paint()
            ..color = (dark ? Colors.black : const Color(0xFFA98F63))
                .withValues(alpha: dark ? 0.35 : 0.45),
        );
        continue;
      }
      final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 1; i < pts.length; i++) {
        final Offset mid = Offset(
          (pts[i - 1].dx + pts[i].dx) / 2,
          (pts[i - 1].dy + pts[i].dy) / 2,
        );
        path.quadraticBezierTo(pts[i - 1].dx, pts[i - 1].dy, mid.dx, mid.dy);
      }
      path.lineTo(pts.last.dx, pts.last.dy);

      canvas.save();
      canvas.translate(1.6, 2.2);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = grooveWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(alpha: dark ? 0.10 : 0.45),
      );
      canvas.restore();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = grooveWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = (dark ? Colors.black : const Color(0xFFA98F63))
              .withValues(alpha: dark ? 0.38 : 0.42),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = grooveWidth * 0.42
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = (dark ? Colors.black : const Color(0xFF8A734C))
              .withValues(alpha: dark ? 0.30 : 0.35),
      );
    }

    // Stones with shadow, radial shading and a soft highlight.
    for (final _Stone stone in stones) {
      final Offset center = Offset(
        stone.pos.dx * size.width,
        stone.pos.dy * size.height,
      );
      final double radius = stone.radiusFactor * size.shortestSide;
      final bool isLifted = identical(stone, lifted);
      final double lift = isLifted ? 1.08 : 1.0;
      final List<Color> shades = _stoneShades[stone.shade % 3];

      canvas.save();
      canvas.translate(
          center.dx, center.dy + radius * (isLifted ? 0.34 : 0.22));
      canvas.rotate(stone.angle);
      canvas.scale(1, 0.78);
      canvas.drawCircle(
        Offset.zero,
        radius * lift,
        Paint()
          ..color = Colors.black.withValues(alpha: isLifted ? 0.30 : 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.restore();

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(stone.angle);
      canvas.scale(1, 0.80);
      final Rect stoneRect =
          Rect.fromCircle(center: Offset.zero, radius: radius * lift);
      canvas.drawCircle(
        Offset.zero,
        radius * lift,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.45),
            radius: 1.05,
            colors: shades,
            stops: const <double>[0, 0.55, 1],
          ).createShader(stoneRect),
      );
      canvas.drawCircle(
        Offset.zero,
        radius * lift,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = shades.last.withValues(alpha: 0.55),
      );
      // Speckles on the stone surface.
      final math.Random stoneRandom =
          math.Random(stone.shade * 97 + (stone.angle * 100).round());
      for (int i = 0; i < 9; i++) {
        final double a = stoneRandom.nextDouble() * math.pi * 2;
        final double d = stoneRandom.nextDouble() * radius * 0.72;
        canvas.drawCircle(
          Offset(math.cos(a) * d, math.sin(a) * d),
          1 + stoneRandom.nextDouble() * 1.8,
          Paint()..color = Colors.white.withValues(alpha: 0.16),
        );
      }
      // Highlight.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(-radius * 0.34, -radius * 0.42),
          width: radius * 0.72,
          height: radius * 0.34,
        ),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.38)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      if (isLifted) {
        canvas.drawCircle(
          Offset.zero,
          radius * lift + 5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = accent.withValues(alpha: 0.8),
        );
      }
      canvas.restore();
    }

    // Inner border to finish the garden tray.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(1),
        const Radius.circular(27),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent.withValues(alpha: dark ? 0.35 : 0.45),
    );
  }

  @override
  bool shouldRepaint(_GardenPainter oldDelegate) => true;
}
