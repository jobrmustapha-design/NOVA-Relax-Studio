import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Quiet Patterns — copy the small target motif tile by tile. Tapping a
/// tile cycles it through three shapes/colours and back to empty. There
/// is no way to fail: when the motif matches, a soft glow says so.
class QuietPatternsExperience extends StatefulWidget {
  const QuietPatternsExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<QuietPatternsExperience> createState() =>
      _QuietPatternsExperienceState();
}

class _QuietPatternsExperienceState extends State<QuietPatternsExperience> {
  static const int _side = 4;
  static const int _tileCount = _side * _side;

  /// Tile states: 0 empty, then one shape/colour per state. Shape and
  /// colour always change together, so tiles stay distinct without
  /// relying on colour alone.
  static const List<Color> _stateColors = <Color>[
    Color(0xFF69DCE4), // 1: circle
    Color(0xFFEBCB83), // 2: diamond
    Color(0xFFD4B9F5), // 3: rounded square
  ];

  final math.Random _random = math.Random();
  List<int> _target = List<int>.filled(_tileCount, 0);
  List<int> _tiles = List<int>.filled(_tileCount, 0);
  bool _complete = false;

  bool get _reduced => widget.settings.reducedMotion;

  int get _matched {
    var count = 0;
    for (var i = 0; i < _tileCount; i++) {
      if (_tiles[i] == _target[i]) count++;
    }
    return count;
  }

  @override
  void initState() {
    super.initState();
    _generate();
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  /// A fresh motif: nine shaped tiles scattered on an empty board, so
  /// the pattern is always reachable and never already complete.
  void _generate() {
    final positions = List<int>.generate(_tileCount, (i) => i)
      ..shuffle(_random);
    _target = List<int>.filled(_tileCount, 0);
    for (final position in positions.take(9)) {
      _target[position] = 1 + _random.nextInt(_stateColors.length);
    }
    _tiles = List<int>.filled(_tileCount, 0);
    _complete = false;
  }

  void _newPattern() {
    setState(_generate);
    unawaited(widget.sound.play('soft'));
    novaHaptic(widget.settings);
  }

  void _onTileTap(int index) {
    setState(() {
      _tiles[index] = (_tiles[index] + 1) % (_stateColors.length + 1);
    });
    unawaited(widget.sound.play('tap'));
    novaHaptic(widget.settings);

    final complete = _matched == _tileCount;
    if (complete && !_complete) {
      unawaited(widget.sound.play('chime'));
      novaHaptic(widget.settings, strong: true);
    }
    if (complete != _complete) {
      setState(() => _complete = complete);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final info = experienceById(ExperienceId.quietPatterns);
    final theme = Theme.of(context);

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      onReset: _newPattern,
      footerText: _complete ? strings.t('patternComplete') : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          children: [
            Text(
              strings.t('patternHint'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            // Target motif preview next to a gentle progress indicator.
            // Flexible column: on narrow screens the texts ellipsize
            // instead of pushing the preview off the edge.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildTargetPreview(context),
                const SizedBox(width: 20),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _complete
                                ? Icons.check_circle_rounded
                                : Icons.grid_view_rounded,
                            size: 20,
                            color: _complete
                                ? const Color(0xFFEBCB83)
                                : info.color,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _complete
                                  ? strings.t('patternComplete')
                                  : '$_matched/$_tileCount',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FilledButton.tonalIcon(
                        onPressed: _newPattern,
                        icon: const Icon(Icons.auto_awesome_rounded),
                        label: Text(
                          strings.t('newPattern'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = math.min(
                    math.min(constraints.maxWidth, constraints.maxHeight),
                    480.0,
                  );
                  return Center(
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _tileCount,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: _side,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemBuilder: (context, index) =>
                            _buildTile(context, index),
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

  Widget _buildTargetPreview(BuildContext context) {
    final strings = widget.settings.strings;
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: strings.t('patternHint'),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.55),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var row = 0; row < _side; row++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var col = 0; col < _side; col++)
                      Padding(
                        padding: const EdgeInsets.all(2.5),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: Center(
                            child: _shape(
                              _target[row * _side + col],
                              13,
                              theme,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTile(BuildContext context, int index) {
    final strings = widget.settings.strings;
    final theme = Theme.of(context);
    final state = _tiles[index];
    final row = index ~/ _side + 1;
    final col = index % _side + 1;

    return Semantics(
      button: true,
      label: '$row · $col',
      value: '$state',
      hint: strings.t('patternHint'),
      onTap: () => _onTileTap(index),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _onTileTap(index),
          child: AnimatedContainer(
            duration:
                _reduced ? Duration.zero : const Duration(milliseconds: 280),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.55),
              border: Border.all(
                color: _complete
                    ? const Color(0xFFEBCB83)
                    : theme.colorScheme.outlineVariant,
                width: _complete ? 2 : 1.2,
              ),
              boxShadow: _complete
                  ? [
                      BoxShadow(
                        color: const Color(0xFFEBCB83).withValues(alpha: 0.28),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: _reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                ),
                child: KeyedSubtree(
                  key: ValueKey<int>(state),
                  child: _shape(state, 34, theme),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One tile shape. State 0 is a faint resting dot.
  Widget _shape(int state, double size, ThemeData theme) {
    if (state == 0) {
      return Container(
        width: size * 0.22,
        height: size * 0.22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.30),
        ),
      );
    }
    final color = _stateColors[state - 1];
    switch (state) {
      case 1:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.85),
            border: Border.all(color: color, width: 1.4),
          ),
        );
      case 2:
        return Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: size * 0.78,
            height: size * 0.78,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.16),
              color: color.withValues(alpha: 0.85),
              border: Border.all(color: color, width: 1.4),
            ),
          ),
        );
      default:
        return Container(
          width: size * 0.88,
          height: size * 0.88,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.30),
            color: color.withValues(alpha: 0.85),
            border: Border.all(color: color, width: 1.4),
          ),
        );
    }
  }
}
