import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Light Canvas — draw glowing multi-stroke ribbons of light.
///
/// Pick a color from the palette, adjust the brush size and draw freely.
/// Every stroke is kept as its own layer so undo removes exactly the last
/// one; clear (or the shell reset) wipes the canvas. Coordinates are
/// normalized, so artwork survives rotation and resizing.
class LightCanvasExperience extends StatefulWidget {
  const LightCanvasExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<LightCanvasExperience> createState() => _LightCanvasExperienceState();
}

class _Stroke {
  _Stroke({required this.color, required this.widthFactor});

  /// Normalized points (0..1) inside the canvas.
  final List<Offset> points = <Offset>[];
  final Color color;

  /// Brush width as a fraction of the canvas shortest side.
  final double widthFactor;
}

class _LightCanvasExperienceState extends State<LightCanvasExperience> {
  static const List<Color> _palette = <Color>[
    Color(0xFF69DCE4), // cyan
    Color(0xFF7DE8C3), // mint
    Color(0xFF9DCEA4), // green
    Color(0xFFF2C879), // gold
    Color(0xFFF0A868), // amber
    Color(0xFFF28BA8), // rose
    Color(0xFFE6B5D7), // pink
    Color(0xFFB79CED), // violet
    Color(0xFF9DAEF5), // periwinkle
    Color(0xFFFFFFFF), // white light
  ];
  static const int _maxStrokes = 160;
  static const int _maxPointsPerStroke = 900;

  final List<_Stroke> _strokes = <_Stroke>[];
  _Stroke? _current;
  int _colorIndex = 0;
  double _brush = 7; // reference pixels, converted when a stroke starts
  Size _canvasSize = Size.zero;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void didUpdateWidget(LightCanvasExperience oldWidget) {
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

  Offset _normalize(Offset local) {
    if (_canvasSize.isEmpty) return Offset.zero;
    return Offset(
      (local.dx / _canvasSize.width).clamp(0.0, 1.0).toDouble(),
      (local.dy / _canvasSize.height).clamp(0.0, 1.0).toDouble(),
    );
  }

  void _play(String name) {
    unawaited(widget.sound.play(name));
  }

  void _onPanDown(DragDownDetails details) {
    // Pan-down fires for taps too, so a tap leaves one glowing dot and a
    // drag continues the very same stroke (no duplicate dot layer).
    if (_canvasSize.isEmpty || _strokes.length >= _maxStrokes) return;
    final _Stroke stroke = _Stroke(
      color: _palette[_colorIndex],
      widthFactor: _brush / _canvasSize.shortestSide,
    );
    stroke.points.add(_normalize(details.localPosition));
    setState(() {
      _current = stroke;
      _strokes.add(stroke);
    });
    _play('soft');
    novaHaptic(widget.settings);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final _Stroke? stroke = _current;
    if (stroke == null || _canvasSize.isEmpty) return;
    if (stroke.points.length >= _maxPointsPerStroke) return;
    final Offset n = _normalize(details.localPosition);
    final double minStep = 2.5 / _canvasSize.shortestSide;
    if (stroke.points.isNotEmpty &&
        (n - stroke.points.last).distance < minStep) {
      return;
    }
    setState(() => stroke.points.add(n));
  }

  void _onPanEnd(DragEndDetails details) {
    _current = null;
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() {
      _strokes.removeLast();
      _current = null;
    });
    _play('tap');
    novaHaptic(widget.settings);
  }

  void _clear() {
    if (_strokes.isEmpty) return;
    setState(() {
      _strokes.clear();
      _current = null;
    });
    _play('soft');
    novaHaptic(widget.settings);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final ExperienceInfo info = experienceById(ExperienceId.lightCanvas);
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final bool reduced = widget.settings.reducedMotion;

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      footerText: strings.t('canvasHint'),
      onReset: _clear,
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
                        _canvasSize = Size(inner.maxWidth, inner.maxHeight);
                        return Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanDown: _onPanDown,
                                onPanUpdate: _onPanUpdate,
                                onPanEnd: _onPanEnd,
                                onPanCancel: () => _current = null,
                                child: CustomPaint(
                                  size: _canvasSize,
                                  painter: _CanvasPainter(
                                    strokes: _strokes,
                                    dark: dark,
                                    accent: info.color,
                                    reduced: reduced,
                                  ),
                                ),
                              ),
                            ),
                            if (_strokes.isEmpty)
                              IgnorePointer(
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.gesture_rounded,
                                        size: 40,
                                        color:
                                            info.color.withValues(alpha: 0.75),
                                      ),
                                      const SizedBox(height: 10),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 32,
                                        ),
                                        child: Text(
                                          strings.t('canvasHint'),
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: dark
                                                ? Colors.white
                                                    .withValues(alpha: 0.72)
                                                : theme.colorScheme
                                                    .onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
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
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.palette_rounded,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                strings.t('colorPalette'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                            IconButton(
                              tooltip: strings.t('undo'),
                              onPressed: _strokes.isEmpty ? null : _undo,
                              icon: const Icon(Icons.undo_rounded),
                            ),
                            IconButton(
                              tooltip: strings.t('clearCanvas'),
                              onPressed: _strokes.isEmpty ? null : _clear,
                              icon: const Icon(
                                Icons.delete_sweep_rounded,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              for (int i = 0; i < _palette.length; i++)
                                Padding(
                                  padding: EdgeInsetsDirectional.only(
                                    end: i == _palette.length - 1 ? 0 : 10,
                                  ),
                                  child: _ColorDot(
                                    color: _palette[i],
                                    selected: i == _colorIndex,
                                    semanticLabel: strings.t('colorPalette'),
                                    onTap: () {
                                      setState(() => _colorIndex = i);
                                      _play('tap');
                                      novaHaptic(widget.settings);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.brush_rounded,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 110),
                              child: Text(
                                strings.t('brushSize'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                            Expanded(
                              child: Slider(
                                value: _brush,
                                min: 2,
                                max: 16,
                                divisions: 14,
                                semanticFormatterCallback: (double v) =>
                                    '${strings.t('brushSize')} '
                                    '${v.toStringAsFixed(0)}',
                                onChanged: (double v) =>
                                    setState(() => _brush = v),
                              ),
                            ),
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: Container(
                                width: _brush,
                                height: _brush,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _palette[_colorIndex],
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: _palette[_colorIndex]
                                          .withValues(alpha: 0.65),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: selected ? 42 : 36,
          height: selected ? 42 : 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: selected ? scheme.onSurface : scheme.outlineVariant,
              width: selected ? 2.6 : 1.2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: selected ? 0.75 : 0.35),
                blurRadius: selected ? 14 : 7,
              ),
            ],
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: color.computeLuminance() > 0.55
                      ? Colors.black87
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter({
    required this.strokes,
    required this.dark,
    required this.accent,
    required this.reduced,
  });

  final List<_Stroke> strokes;
  final bool dark;
  final Color accent;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    // The canvas stays deep and dark in both themes so light strokes glow;
    // light mode simply lifts it to a soft dusk tone.
    final Paint bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const <Color>[Color(0xFF0B1026), Color(0xFF171233)]
            : const <Color>[Color(0xFF2A2A4A), Color(0xFF3A2E55)],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    // Quiet starfield behind the artwork.
    final math.Random seeded = math.Random(11);
    for (int i = 0; i < 70; i++) {
      final Offset p = Offset(
        seeded.nextDouble() * size.width,
        seeded.nextDouble() * size.height,
      );
      canvas.drawCircle(
        p,
        0.7 + seeded.nextDouble() * 1.3,
        Paint()
          ..color =
              Colors.white.withValues(alpha: 0.10 + seeded.nextDouble() * 0.22),
      );
    }

    final double shortest = size.shortestSide;
    for (final _Stroke stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final List<Offset> pts = stroke.points
          .map((Offset n) => Offset(n.dx * size.width, n.dy * size.height))
          .toList();
      final double width =
          (stroke.widthFactor * shortest).clamp(1.5, 40.0).toDouble();

      if (pts.length == 1) {
        _drawGlowDot(canvas, pts.first, width, stroke.color);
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

      // Outer halo, colored body, bright core.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = stroke.color.withValues(alpha: 0.22)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            reduced ? 4 : 9,
          ),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = stroke.color.withValues(alpha: 0.92),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, width * 0.38)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color.lerp(stroke.color, Colors.white, 0.72)!
              .withValues(alpha: 0.95),
      );
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(27)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent.withValues(alpha: 0.4),
    );
  }

  void _drawGlowDot(Canvas canvas, Offset center, double width, Color color) {
    canvas.drawCircle(
      center,
      width * 1.5,
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, reduced ? 4 : 9),
    );
    canvas.drawCircle(
      center,
      math.max(1.6, width / 2),
      Paint()..color = color.withValues(alpha: 0.95),
    );
    canvas.drawCircle(
      center,
      math.max(0.8, width * 0.19),
      Paint()
        ..color =
            Color.lerp(color, Colors.white, 0.72)!.withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(_CanvasPainter oldDelegate) => true;
}
