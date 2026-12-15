import 'dart:async';

import 'package:flutter/material.dart';

import '../business/premium_features.dart';
import '../core/experience.dart';
import '../core/motion.dart';
import '../core/nova_theme.dart';
import '../core/ritual.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import '../core/widgets.dart';
import 'daily_pause.dart';
import 'settings_page.dart';

/// Premium, calm home screen for NOVA Relax Studio.
///
/// Healthy retention only: the daily pause ritual and gentle streak
/// (Phase 0 blocs 1-2, plan v2 §4 — grace days, never guilt), optional
/// favourites and a simple session/minute counter.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.settings,
    required this.sound,
    required this.onOpen,
    this.onLockedExperience,
    this.tier = NovaAccessTier.free,
    this.preview,
    this.isPremium = false,
    this.isPremiumEntitled = false,
    this.onStartDailyPause,
    this.onOpenPremium,
    this.onOpenPrograms,
    this.onPrivacyOptions,
    this.bottomBanner,
  });

  final NovaSettings settings;
  final NovaSound sound;
  final void Function(ExperienceInfo) onOpen;

  /// Clic sur une expérience Premium verrouillée : écran Premium
  /// honnête (aperçu rewarded 1/jour ou paywall), jamais un mur muet.
  final void Function(ExperienceInfo)? onLockedExperience;

  /// Niveau d'accès durable (5 gratuites / 7 Premium, 15/12/2026).
  final NovaAccessTier tier;

  /// Aperçu rewarded actif, s'il y en a un (une expérience, une séance).
  final ExperiencePreview? preview;

  /// Accès aux fonctions Premium (thèmes, ambiances, programmes) :
  /// niveau Premium uniquement, ni déblocage ni aperçu.
  final bool isPremium;

  /// Premium acheté et validé (entitlement) : remplacements de la
  /// pause du jour illimités. L'aperçu récompensé ne suffit pas.
  final bool isPremiumEntitled;

  /// Lance la session de pause du jour ; à défaut, l'expérience
  /// tirée s'ouvre simplement via [onOpen].
  final void Function(DailyPausePick pick)? onStartDailyPause;
  final VoidCallback? onOpenPremium;
  final VoidCallback? onOpenPrograms;
  final VoidCallback? onPrivacyOptions;

  /// Optional discreet home banner (ads policy enforced by caller).
  final Widget? bottomBanner;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  /// 'all', 'favorites', or an experience category
  /// ('flow' / 'create' / 'play' / 'breathe').
  String _filter = 'all';

  NovaSettings get _settings => widget.settings;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ExperienceInfo? get _lastExperience {
    final last = _settings.lastExperience;
    if (last == null) return null;
    for (final info in kExperiences) {
      if (info.id.name == last) return info;
    }
    return null;
  }

  bool _isAccessible(ExperienceInfo info) => isExperienceAccessible(
        info.id,
        tier: widget.tier,
        preview: widget.preview,
      );

  bool _isPreview(ExperienceInfo info) =>
      widget.tier == NovaAccessTier.free &&
      widget.preview != null &&
      widget.preview!.experience == info.id &&
      widget.preview!.isActiveAt(DateTime.now());

  void _open(ExperienceInfo info) {
    unawaited(widget.sound.play('tap'));
    novaHaptic(_settings);
    if (!_isAccessible(info)) {
      // Verrouillée : écran Premium honnête, jamais d'ouverture
      // silencieuse ni de bouton mort.
      final locked = widget.onLockedExperience;
      if (locked != null) {
        locked(info);
      } else {
        widget.onOpenPremium?.call();
      }
      return;
    }
    widget.onOpen(info);
  }

  void _toggleFavorite(ExperienceInfo info) {
    unawaited(widget.sound.play('soft'));
    novaHaptic(_settings);
    unawaited(_settings.toggleFavorite(info.id));
  }

  void _openSettings() {
    unawaited(widget.sound.play('tap'));
    novaHaptic(_settings);
    unawaited(
      Navigator.of(context).push(
        novaRoute<void>(
          SettingsPage(
            settings: _settings,
            sound: widget.sound,
            isPremium: widget.isPremium,
            onOpenPremium: widget.onOpenPremium,
            onPrivacyOptions: widget.onPrivacyOptions,
          ),
          reducedMotion: _settings.reducedMotion,
        ),
      ),
    );
  }

  String _categoryLabel(String category) {
    final s = _settings.strings;
    switch (category) {
      case 'flow':
        return s.t('categoryFlow');
      case 'create':
        return s.t('categoryCreate');
      case 'play':
        return s.t('categoryPlay');
      case 'breathe':
        return s.t('categoryBreathe');
      default:
        return category;
    }
  }

  List<ExperienceInfo> get _visibleExperiences {
    final s = _settings.strings;
    final query = _query.trim().toLowerCase();
    return kExperiences.where((info) {
      if (_filter == 'favorites' && !_settings.isFavorite(info.id)) {
        return false;
      }
      if (_filter != 'all' &&
          _filter != 'favorites' &&
          info.category != _filter) {
        return false;
      }
      if (query.isEmpty) return true;
      final haystack = <String>[
        s.expName(info.id),
        s.expTagline(info.id),
        s.expDesc(info.id),
        _categoryLabel(info.category),
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final theme = Theme.of(context);
        final s = _settings.strings;
        final reduced = _settings.reducedMotion;
        final visible = _visibleExperiences;
        final last = _lastExperience;

        return Scaffold(
          // Bannière ancrée hors du défilement : visible dès
          // l'accueil, jamais en surimpression (correction du clic
          // pub sans réponse, 15/12/2026).
          bottomNavigationBar: widget.bottomBanner,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 32),
                  children: <Widget>[
                    FadeSlideIn(
                      reducedMotion: reduced,
                      child: _buildHeader(context),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 40),
                      reducedMotion: reduced,
                      child: DailyPauseCard(
                        settings: _settings,
                        isPremiumEntitled: widget.isPremiumEntitled,
                        hasPremiumAccess: widget.isPremium,
                        allowedExperiences: accessibleExperiences(widget.tier),
                        onStart: (pick) {
                          unawaited(widget.sound.play('tap'));
                          novaHaptic(_settings);
                          final start = widget.onStartDailyPause;
                          if (start != null) {
                            start(pick);
                          } else {
                            widget.onOpen(experienceById(pick.experience));
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 60),
                      reducedMotion: reduced,
                      child: _buildHero(context),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 120),
                      reducedMotion: reduced,
                      child: _buildStats(context),
                    ),
                    if (last != null) ...<Widget>[
                      const SizedBox(height: 12),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 220),
                        reducedMotion: reduced,
                        child: _buildContinue(context, last),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 260),
                      reducedMotion: reduced,
                      child: _buildShortSessions(context),
                    ),
                    if (widget.onOpenPrograms != null ||
                        widget.onOpenPremium != null) ...<Widget>[
                      const SizedBox(height: 24),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 280),
                        reducedMotion: reduced,
                        child: _buildPremiumEntries(context),
                      ),
                    ],
                    const SizedBox(height: 28),
                    SectionHeader(
                      title: s.t('explore'),
                      subtitle: s.t('exploreSub'),
                    ),
                    const SizedBox(height: 12),
                    _buildSearch(context),
                    const SizedBox(height: 12),
                    _buildFilters(context),
                    const SizedBox(height: 16),
                    if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: <Widget>[
                            Icon(
                              Icons.search_off_rounded,
                              size: 40,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.t('noResults'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      _buildGrid(context, visible),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPremiumEntries(BuildContext context) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    Widget entry({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback? onTap,
    }) {
      return Expanded(
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, color: NovaColors.gold, size: 26),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (widget.onOpenPrograms != null)
          entry(
            icon: Icons.route_rounded,
            title: s.t('program.title'),
            subtitle: s.t('program.subtitle'),
            onTap: widget.onOpenPrograms,
          ),
        if (widget.onOpenPrograms != null && widget.onOpenPremium != null)
          const SizedBox(width: 12),
        if (widget.onOpenPremium != null)
          entry(
            icon: Icons.workspace_premium_rounded,
            title: s.t('paywall.title'),
            subtitle: widget.isPremium
                ? s.t('paywall.current')
                : s.t('paywall.subtitle'),
            onTap: widget.onOpenPremium,
          ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    return Row(
      children: <Widget>[
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[NovaColors.navy, NovaColors.cyan],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'NOVA',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.4,
                ),
              ),
              // No maxLines/ellipsis: the tagline wraps onto a second
              // line on narrow screens instead of being cut off.
              Text(
                s.t('appTagline'),
                softWrap: true,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _openSettings,
          tooltip: s.t('settings'),
          icon: const Icon(Icons.settings_rounded),
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Reserve space at the end side for the decorative orbs so the
          // title/subtitle can never slide underneath them, whatever the
          // screen width or text scale. Orbs are painted first (behind
          // the text) and pushed mostly outside the card.
          final orbReserve = constraints.maxWidth < 400 ? 64.0 : 112.0;
          return Stack(
            children: <Widget>[
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        NovaColors.deepNavy,
                        NovaColors.navy,
                        NovaColors.cyan,
                      ],
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                    ),
                  ),
                ),
              ),
              const PositionedDirectional(
                end: -44,
                top: -44,
                child: IgnorePointer(
                  child: GradientOrb(color: NovaColors.gold, size: 116),
                ),
              ),
              const PositionedDirectional(
                end: 28,
                bottom: -52,
                child: IgnorePointer(
                  child: GradientOrb(color: NovaColors.cyan, size: 92),
                ),
              ),
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  24,
                  28,
                  24 + orbReserve,
                  28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      s.t('homeTitle'),
                      softWrap: true,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Text(
                        s.t('homeSubtitle'),
                        softWrap: true,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStats(BuildContext context) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    final minutes = _settings.totalSeconds ~/ 60;
    return Row(
      children: <Widget>[
        Expanded(
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                const Icon(Icons.spa_rounded, color: NovaColors.cyan),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${_settings.sessions}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s.t('sessions'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                const Icon(Icons.schedule_rounded, color: NovaColors.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$minutes',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s.t('minutes'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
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
    );
  }

  Widget _buildContinue(BuildContext context, ExperienceInfo info) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    return GlassCard(
      onTap: () => _open(info),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          _experienceIcon(info, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s.t('lastSession'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  s.expName(info.id),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _open(info),
            child: Text(s.t('continueSession')),
          ),
        ],
      ),
    );
  }

  Widget _buildShortSessions(BuildContext context) {
    final s = _settings.strings;
    // Gentle, optional entry points — the user chooses the length,
    // nothing is imposed and there is no penalty for stopping early.
    final options = <(String, ExperienceId)>[
      (s.t('oneMinute'), ExperienceId.breathingGlow),
      (s.t('threeMinutes'), ExperienceId.softBubbles),
      (s.t('fiveMinutes'), ExperienceId.liquidFlow),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(title: s.t('startSession')),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var i = 0; i < options.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _buildShortSessionCard(
                  context,
                  label: options[i].$1,
                  info: experienceById(options[i].$2),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildShortSessionCard(
    BuildContext context, {
    required String label,
    required ExperienceInfo info,
  }) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    return PressableScale(
      onTap: () => _open(info),
      reducedMotion: _settings.reducedMotion,
      semanticLabel: '$label — ${s.expName(info.id)}',
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Column(
          children: <Widget>[
            _experienceIcon(info, size: 48),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              s.expName(info.id),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearch(BuildContext context) {
    final s = _settings.strings;
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (value) => setState(() => _query = value),
      decoration: InputDecoration(
        hintText: s.t('searchHint'),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: NovaColors.cyan, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    final s = _settings.strings;
    final filters = <(String, String, IconData?)>[
      ('all', s.t('all'), Icons.grid_view_rounded),
      ('favorites', s.t('favorites'), Icons.favorite_rounded),
      ('flow', s.t('categoryFlow'), null),
      ('create', s.t('categoryCreate'), null),
      ('play', s.t('categoryPlay'), null),
      ('breathe', s.t('categoryBreathe'), null),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (var i = 0; i < filters.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            PillChip(
              label: filters[i].$2,
              icon: filters[i].$3,
              selected: _filter == filters[i].$1,
              onTap: () {
                novaHaptic(_settings);
                setState(() => _filter = filters[i].$1);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGrid(BuildContext context, List<ExperienceInfo> visible) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Two columns, with a taller ratio on narrow screens so names
        // and taglines never overflow on small phones.
        final ratio = constraints.maxWidth < 360
            ? 0.72
            : constraints.maxWidth < 520
                ? 0.82
                : 1.05;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visible.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: ratio,
          ),
          itemBuilder: (context, index) =>
              _buildExperienceCard(context, visible[index]),
        );
      },
    );
  }

  Widget _buildExperienceCard(BuildContext context, ExperienceInfo info) {
    final theme = Theme.of(context);
    final s = _settings.strings;
    final isFavorite = _settings.isFavorite(info.id);
    return GlassCard(
      onTap: () => _open(info),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _experienceIcon(info, size: 52),
              const Spacer(),
              IconButton(
                onPressed: () => _toggleFavorite(info),
                tooltip: isFavorite ? s.t('unfavorite') : s.t('favorite'),
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFavorite ? NovaColors.gold : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            s.expName(info.id),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              s.expTagline(info.id),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: info.color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _categoryLabel(info.category),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!_isAccessible(info))
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: NovaColors.gold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.lock_rounded,
                        size: 13,
                        color: NovaColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.t('premium.badge'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: NovaColors.gold,
                        ),
                      ),
                    ],
                  ),
                )
              else if (_isPreview(info))
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: NovaColors.cyan.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 13,
                        color: NovaColors.cyan,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.t('premium.previewBadge'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: NovaColors.cyan,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _experienceIcon(ExperienceInfo info, {required double size}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            info.color.withValues(alpha: 0.95),
            info.color.withValues(alpha: 0.55),
          ],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(info.icon, color: Colors.white, size: size * 0.52),
    );
  }
}
