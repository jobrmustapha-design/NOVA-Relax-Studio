import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import 'experience_shell.dart';

/// Color Match — a gentle memory game: flip two cards, keep the pairs you
/// find. No timer, no score, no failure; mismatches simply turn back over.
class ColorMatchExperience extends StatefulWidget {
  const ColorMatchExperience({
    super.key,
    required this.settings,
    required this.sound,
  });

  final NovaSettings settings;
  final NovaSound sound;

  @override
  State<ColorMatchExperience> createState() => _ColorMatchExperienceState();
}

class _PairStyle {
  const _PairStyle(this.color, this.icon);

  final Color color;
  final IconData icon;
}

class _CardState {
  _CardState(this.pairId);

  final int pairId;
  bool faceUp = false;
  bool matched = false;
}

class _ColorMatchExperienceState extends State<ColorMatchExperience> {
  /// Each pair has its own colour AND its own shape, so the game stays
  /// readable for colour-blind players.
  static const List<_PairStyle> _pairs = <_PairStyle>[
    _PairStyle(Color(0xFFE8A9A1), Icons.favorite_rounded),
    _PairStyle(Color(0xFF76BDEB), Icons.water_drop_rounded),
    _PairStyle(Color(0xFF9DCEA4), Icons.spa_rounded),
    _PairStyle(Color(0xFFEBCB83), Icons.star_rounded),
    _PairStyle(Color(0xFFD4B9F5), Icons.nights_stay_rounded),
    _PairStyle(Color(0xFF77D8C2), Icons.eco_rounded),
  ];

  final math.Random _random = math.Random();
  List<_CardState> _cards = <_CardState>[];
  int? _firstFlipped;
  bool _locked = false;
  Timer? _flipBackTimer;

  bool get _reduced => widget.settings.reducedMotion;

  int get _pairsFound => _cards.where((c) => c.matched).length ~/ 2;

  bool get _allMatched => _pairsFound == _pairs.length;

  @override
  void initState() {
    super.initState();
    _deal();
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _flipBackTimer?.cancel();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _deal() {
    final ids = <int>[
      for (var i = 0; i < _pairs.length; i++) ...[i, i],
    ]..shuffle(_random);
    _cards = ids.map(_CardState.new).toList();
    _firstFlipped = null;
    _locked = false;
  }

  void _shuffle() {
    _flipBackTimer?.cancel();
    setState(_deal);
    unawaited(widget.sound.play('soft'));
    novaHaptic(widget.settings);
  }

  void _onCardTap(int index) {
    if (_locked) return;
    final card = _cards[index];
    if (card.faceUp || card.matched) return;

    setState(() => card.faceUp = true);
    unawaited(widget.sound.play('tap'));
    novaHaptic(widget.settings);

    final first = _firstFlipped;
    if (first == null) {
      _firstFlipped = index;
      return;
    }
    _firstFlipped = null;

    if (_cards[first].pairId == card.pairId) {
      setState(() {
        _cards[first].matched = true;
        card.matched = true;
      });
      unawaited(widget.sound.play('chime'));
      novaHaptic(widget.settings, strong: true);
      return;
    }

    // Gentle mismatch: both cards rest face up for a moment, then turn
    // back over. Nothing is lost.
    _locked = true;
    _flipBackTimer?.cancel();
    _flipBackTimer = Timer(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      setState(() {
        _cards[first].faceUp = false;
        card.faceUp = false;
        _locked = false;
      });
      unawaited(widget.sound.play('soft'));
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final info = experienceById(ExperienceId.colorMatch);
    final theme = Theme.of(context);

    return ExperienceShell(
      info: info,
      settings: widget.settings,
      sound: widget.sound,
      onReset: _shuffle,
      footerText: _allMatched
          ? strings.t('wellDone')
          : '${strings.t('pairsFound')}: $_pairsFound/${_pairs.length}',
      // Flexible grid + pinned button: the cards shrink to the space left
      // above the shuffle button, which is therefore always visible
      // without scrolling, on any screen height.
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Text(
                  strings.t('matchHint'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _allMatched
                          ? Icons.check_circle_rounded
                          : Icons.palette_rounded,
                      size: 20,
                      color: info.color,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _allMatched
                            ? strings.t('wellDone')
                            : '${strings.t('pairsFound')}: '
                                '$_pairsFound/${_pairs.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth > 480 ? 4 : 3;
                      final rows = (_cards.length / columns).ceil();
                      const spacing = 12.0;
                      final cellWidth =
                          (constraints.maxWidth - spacing * (columns - 1)) /
                              columns;
                      final cellHeight =
                          (constraints.maxHeight - spacing * (rows - 1)) / rows;
                      // Exact aspect ratio: the whole grid fits the
                      // available height, nothing is cut off.
                      final aspect =
                          cellHeight > 0 ? cellWidth / cellHeight : 0.82;
                      return GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _cards.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          childAspectRatio: aspect,
                        ),
                        itemBuilder: (context, index) =>
                            _buildCard(context, index),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: _shuffle,
                  icon: const Icon(Icons.shuffle_rounded),
                  label: Text(
                    strings.t('shuffle'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, int index) {
    final strings = widget.settings.strings;
    final card = _cards[index];
    final style = _pairs[card.pairId];
    final theme = Theme.of(context);
    final revealed = card.faceUp || card.matched;

    final front = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: style.color.withValues(alpha: card.matched ? 0.28 : 0.20),
        border: Border.all(
          color: style.color.withValues(alpha: card.matched ? 0.95 : 0.65),
          width: card.matched ? 2 : 1.2,
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Icon(style.icon, size: 38, color: style.color),
            ),
          ),
          if (card.matched)
            PositionedDirectional(
              top: 6,
              end: 6,
              child: Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: style.color,
              ),
            ),
        ],
      ),
    );

    final back = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            theme.colorScheme.surfaceContainerHighest,
            theme.colorScheme.surfaceContainer,
          ],
        ),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
          width: 1.2,
        ),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 26,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: !card.matched,
      selected: card.matched,
      label: '${strings.t('matchHint')} ${index + 1}',
      // The pair number is only exposed once the card is revealed, exactly
      // like its colour and shape become visible.
      value: revealed ? '${card.pairId + 1}' : '',
      onTap: () => _onCardTap(index),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _onCardTap(index),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: revealed ? 1 : 0),
            duration:
                _reduced ? Duration.zero : const Duration(milliseconds: 380),
            curve: Curves.easeInOut,
            builder: (context, value, _) {
              final showFront = value >= 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(math.pi * value),
                child: showFront
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(math.pi),
                        child: front,
                      )
                    : back,
              );
            },
          ),
        ),
      ),
    );
  }
}
