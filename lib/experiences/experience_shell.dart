import 'dart:async';

import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/l10n.dart';
import '../core/motion.dart';
import '../core/nova_theme.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import '../features/settings_page.dart';

/// Shared frame for every experience: app bar (back, title, favorite,
/// optional reset/pause, settings), a subtle gradient tinted with the
/// experience color, its description, the experience itself and an
/// optional footer line (moments counter and the like).
///
/// All visible text comes from `settings.strings`; layout uses
/// directional padding and rows only, so RTL mirrors correctly.
class ExperienceShell extends StatelessWidget {
  const ExperienceShell({
    super.key,
    required this.info,
    required this.settings,
    required this.sound,
    required this.child,
    this.footerText,
    this.onReset,
    this.paused = false,
    this.onTogglePause,
  });

  final ExperienceInfo info;
  final NovaSettings settings;
  final NovaSound sound;
  final Widget child;

  /// Optional quiet line under the experience, already localized by the
  /// caller (for example a moments count). Hidden when null or empty.
  final String? footerText;

  /// Shown as a reset action only when provided.
  final VoidCallback? onReset;

  /// Current pause state, reflected by the pause/resume action.
  final bool paused;

  /// Shown as a pause/resume action only when provided.
  final VoidCallback? onTogglePause;

  String _categoryKey() {
    switch (info.category) {
      case 'create':
        return 'categoryCreate';
      case 'play':
        return 'categoryPlay';
      case 'breathe':
        return 'categoryBreathe';
      case 'flow':
      default:
        return 'categoryFlow';
    }
  }

  void _tapFeedback() {
    unawaited(sound.play('tap'));
    novaHaptic(settings);
  }

  void _openSettings(BuildContext context) {
    _tapFeedback();
    unawaited(
      Navigator.of(context).push<void>(
        novaRoute<void>(
          SettingsPage(settings: settings),
          reducedMotion: settings.reducedMotion,
        ),
      ),
    );
  }

  /// App-bar actions. On narrow screens the secondary actions (reset,
  /// pause/resume, settings) move into an overflow menu so the title
  /// keeps enough room and is never truncated; the favorite toggle
  /// stays visible. Wide screens keep every icon inline.
  List<Widget> _appBarActions(
    BuildContext context,
    S strings,
    bool favorite,
  ) {
    final compact = MediaQuery.sizeOf(context).width < 480;
    final favoriteButton = IconButton(
      icon: Icon(
        favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: favorite ? NovaColors.gold : null,
      ),
      tooltip: strings.t(favorite ? 'unfavorite' : 'favorite'),
      onPressed: () {
        unawaited(sound.play(favorite ? 'tap' : 'chime'));
        novaHaptic(settings);
        unawaited(settings.toggleFavorite(info.id));
      },
    );

    if (!compact) {
      return <Widget>[
        favoriteButton,
        if (onReset != null)
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: strings.t('reset'),
            onPressed: () {
              _tapFeedback();
              onReset!();
            },
          ),
        if (onTogglePause != null)
          IconButton(
            icon: Icon(
              paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            ),
            tooltip: strings.t(paused ? 'resume' : 'pause'),
            onPressed: () {
              _tapFeedback();
              onTogglePause!();
            },
          ),
        IconButton(
          icon: const Icon(Icons.tune_rounded),
          tooltip: strings.t('settings'),
          onPressed: () => _openSettings(context),
        ),
        const SizedBox(width: 4),
      ];
    }

    PopupMenuItem<String> menuItem(
      String value,
      IconData icon,
      String label,
    ) {
      return PopupMenuItem<String>(
        value: value,
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Flexible(child: Text(label)),
          ],
        ),
      );
    }

    return <Widget>[
      favoriteButton,
      PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded),
        tooltip: strings.t('moreOptions'),
        onSelected: (value) {
          switch (value) {
            case 'reset':
              _tapFeedback();
              onReset?.call();
            case 'pause':
              _tapFeedback();
              onTogglePause?.call();
            case 'settings':
              _openSettings(context);
          }
        },
        itemBuilder: (context) => <PopupMenuEntry<String>>[
          if (onReset != null)
            menuItem('reset', Icons.refresh_rounded, strings.t('reset')),
          if (onTogglePause != null)
            menuItem(
              'pause',
              paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              strings.t(paused ? 'resume' : 'pause'),
            ),
          menuItem('settings', Icons.tune_rounded, strings.t('settings')),
        ],
      ),
      const SizedBox(width: 4),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild the frame when settings change (favorite toggled, language
    // or theme switched in Settings). The experience [child] is the same
    // widget instance throughout, so its subtree is not rebuilt.
    return AnimatedBuilder(
      animation: settings,
      builder: (BuildContext context, Widget? _) {
        final strings = settings.strings;
        final ThemeData theme = Theme.of(context);
        final ColorScheme scheme = theme.colorScheme;
        final bool dark = theme.brightness == Brightness.dark;
        final bool favorite = settings.isFavorite(info.id);
        final String? footer = footerText;

        final Color tintedTop = Color.alphaBlend(
          info.color.withValues(alpha: dark ? 0.16 : 0.13),
          scheme.surface,
        );
        final Color tintedBottom = Color.alphaBlend(
          NovaColors.cyan.withValues(alpha: dark ? 0.07 : 0.05),
          scheme.surface,
        );

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[tintedTop, scheme.surface, tintedBottom],
              stops: const <double>[0, 0.45, 1],
            ),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: IconButton(
                // Icons.arrow_back mirrors itself in RTL.
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: strings.t('back'),
                onPressed: () {
                  _tapFeedback();
                  unawaited(Navigator.of(context).maybePop());
                },
              ),
              titleSpacing: 0,
              title: Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: info.color.withValues(alpha: dark ? 0.22 : 0.18),
                    ),
                    child: Icon(info.icon, size: 18, color: info.color),
                  ),
                  const SizedBox(width: 8),
                  // Never ellipsized: the name scales down slightly if
                  // space is tight (long names + several actions), so
                  // "Breathing Glow" & co. always stay fully readable.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        strings.expName(info.id),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ],
              ),
              actions: _appBarActions(context, strings, favorite),
            ),
            body: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      20,
                      4,
                      20,
                      0,
                    ),
                    child: FadeSlideIn(
                      reducedMotion: settings.reducedMotion,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            strings.t(_categoryKey()),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: info.color,
                              fontWeight: FontWeight.w700,
                              // Letter-spacing would break Arabic joins.
                              letterSpacing: strings.isRtl ? 0 : 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            strings.expDesc(info.id),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: FadeSlideIn(
                      delay: const Duration(milliseconds: 80),
                      reducedMotion: settings.reducedMotion,
                      child: child,
                    ),
                  ),
                  if (footer != null && footer.isNotEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        20,
                        8,
                        20,
                        14,
                      ),
                      child: FadeSlideIn(
                        delay: const Duration(milliseconds: 140),
                        reducedMotion: settings.reducedMotion,
                        child: Text(
                          footer,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
