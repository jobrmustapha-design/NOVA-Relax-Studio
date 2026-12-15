import 'dart:async';

import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/nova_theme.dart';
import '../core/ritual.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import '../core/widgets.dart';

/// Carte « Pause du jour » en tête d'accueil (Phase 0 bloc 1) et
/// série douce (bloc 2), selon le plan v2 §4.
///
/// La pause est tirée localement, identique toute la journée ;
/// « Autre pause » est gratuit 1 fois/jour, illimité en Premium via
/// l'entitlement existant ([isPremiumEntitled]). Aucun paywall n'est
/// forcé ici : quota épuisé = bouton désactivé et note calme.
class DailyPauseCard extends StatelessWidget {
  const DailyPauseCard({
    super.key,
    required this.settings,
    required this.onStart,
    this.isPremiumEntitled = false,
    this.hasPremiumAccess = false,
    this.allowedExperiences,
    this.today,
  });

  final NovaSettings settings;

  /// Lance la session de pause du jour pour le tirage courant.
  final void Function(DailyPausePick pick) onStart;

  /// Premium acheté et validé (entitlement) : remplacements illimités.
  final bool isPremiumEntitled;

  /// Accès Premium au sens large (achat ou aperçu récompensé) :
  /// ambiance Premium audible et modifiable.
  final bool hasPremiumAccess;

  /// Expériences accessibles au niveau courant : en Free, le tirage
  /// ne propose que les 5 gratuites, jamais un mur Premium.
  final Set<ExperienceId>? allowedExperiences;

  /// Jour civil injectable pour les tests/captures ; défaut : aujourd'hui.
  final int? today;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final theme = Theme.of(context);
        final s = settings.strings;
        final ordinal = today ?? todayOrdinal();
        final pick = settings.dailyPickFor(ordinal,
            allowedExperiences: allowedExperiences);
        final info = experienceById(pick.experience);
        final done = settings.isPauseDone(ordinal);
        final display = settings.streak.displayFor(ordinal);
        final quotaUsed = !isPremiumEntitled && settings.replacementsUsed >= 1;

        return GlassCard(
          borderColor: NovaColors.gold.withValues(alpha: 0.55),
          padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      s.t('pause.title'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: NovaColors.gold,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  if (done)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 200),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: NovaColors.cyan.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: NovaColors.cyan,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                s.t('pause.doneToday'),
                                softWrap: true,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                s.t('pause.subtitle'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          info.color.withValues(alpha: 0.95),
                          info.color.withValues(alpha: 0.55),
                        ],
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                      ),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: Icon(info.icon, color: Colors.white, size: 31),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          s.expName(info.id),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.expTagline(info.id),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _metaChip(
                      context,
                      icon: Icons.flag_rounded,
                      label: s.t('goal.${settings.goal.name}'),
                      maxWidth: constraints.maxWidth,
                    ),
                    _metaChip(
                      context,
                      icon: Icons.schedule_rounded,
                      label: s.t('moment.${settings.moment.name}'),
                      maxWidth: constraints.maxWidth,
                    ),
                    _metaChip(
                      context,
                      icon: Icons.timer_outlined,
                      label: switch (settings.durationMinutes) {
                        1 => s.t('oneMinute'),
                        5 => s.t('fiveMinutes'),
                        _ => s.t('threeMinutes'),
                      },
                      maxWidth: constraints.maxWidth,
                    ),
                    _ambienceChip(
                      context,
                      ordinal,
                      pick,
                      maxWidth: constraints.maxWidth,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _streakLine(context, display),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final startButton = FilledButton.icon(
                    onPressed: () => onStart(pick),
                    icon: Icon(
                      done ? Icons.replay_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      done ? s.t('pause.doAgain') : s.t('startSession'),
                    ),
                  );
                  final otherButton = OutlinedButton.icon(
                    onPressed: quotaUsed
                        ? null
                        : () {
                            novaHaptic(settings);
                            unawaited(
                              settings.replaceDailyPause(
                                ordinal,
                                isPremiumEntitled: isPremiumEntitled,
                                allowedExperiences: allowedExperiences,
                              ),
                            );
                          },
                    icon: const Icon(Icons.shuffle_rounded),
                    label: Text(s.t('pause.other')),
                  );
                  if (constraints.maxWidth < 280) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        startButton,
                        const SizedBox(height: 10),
                        otherButton,
                      ],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(child: startButton),
                      const SizedBox(width: 12),
                      Expanded(child: otherButton),
                    ],
                  );
                },
              ),
              if (quotaUsed) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  '${s.t('pause.otherUsed')} · ${s.t('pause.otherNote')}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _metaChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required double maxWidth,
  }) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 16, color: NovaColors.cyan),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                softWrap: true,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ambiance suggérée, modifiable avant de commencer par tap
  /// (cycle) quand l'accès Premium est actif ; en gratuit elle est
  /// nommée honnêtement « avec Premium », les sons doux de
  /// l'expérience restant ceux de base (§4.2/§4.3).
  Widget _ambienceChip(
    BuildContext context,
    int ordinal,
    DailyPausePick pick, {
    required double maxWidth,
  }) {
    final theme = Theme.of(context);
    final s = settings.strings;
    final label = hasPremiumAccess
        ? '${s.t('pause.ambienceSuggested')} : '
            '${s.t('ambience.${pick.ambience}')}'
        : '${s.t('ambience.${pick.ambience}')} · '
            '${s.t('pause.ambiencePremium')}';
    final chip = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: NovaColors.gold.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              hasPremiumAccess
                  ? Icons.music_note_rounded
                  : Icons.lock_outline_rounded,
              size: 16,
              color: NovaColors.gold,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                softWrap: true,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!hasPremiumAccess) return chip;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () {
        novaHaptic(settings);
        final pool = kAmbiencePoolByMoment[settings.moment]!;
        final next = pool[(pool.indexOf(pick.ambience) + 1) % pool.length];
        unawaited(settings.setDailyAmbience(
          ordinal,
          next,
          allowedExperiences: allowedExperiences,
        ));
      },
      child: chip,
    );
  }

  /// Série douce : jamais culpabilisante, historique toujours visible.
  Widget _streakLine(BuildContext context, StreakDisplay display) {
    final theme = Theme.of(context);
    final s = settings.strings;
    final String text = switch (display.kind) {
      StreakDisplayKind.none => s.t('pause.streakStart'),
      StreakDisplayKind.alive => '${s.t('pause.streak')} : ${display.length} '
          '${display.length == 1 ? s.t('pause.streakDay') : s.t('pause.streakDays')}',
      StreakDisplayKind.graceInProgress =>
        '${s.t('pause.streak')} : ${display.length} '
            '${display.length == 1 ? s.t('pause.streakDay') : s.t('pause.streakDays')}. '
            '${s.t('pause.streakGrace')}',
      StreakDisplayKind.restarted => s.t('pause.streakRestart'),
    };
    final showBest = display.best > 0 &&
        (display.kind == StreakDisplayKind.restarted ||
            display.best > display.length);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Icon(Icons.spa_rounded, size: 20, color: NovaColors.gold),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            showBest
                ? '${text.endsWith('.') ? text : '$text.'} '
                    '${s.t('pause.streakBest')} : ${display.best}.'
                : text,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
          ),
        ),
      ],
    );
  }
}

enum _SessionPhase { running, completed, partial, continued }

/// Session de pause du jour : l'expérience plein écran, un minuteur
/// doux en dessous (jamais superposé aux contrôles de l'expérience),
/// fin en fondu sans alarme.
///
/// Durée mesurée en chronomètre monotone ([Stopwatch]) : changer
/// l'heure de l'appareil ne fausse rien. Une session à cheval sur
/// minuit appartient au jour de son démarrage ([DailyPausePick.ordinal]).
/// Complétion : durée écoulée ou fin manuelle après ≥ 60 % (§4.4) ;
/// en dessous, les minutes comptent dans les statistiques existantes.
class PauseSessionPage extends StatefulWidget {
  const PauseSessionPage({
    super.key,
    required this.settings,
    required this.sound,
    required this.pick,
    required this.sessionDuration,
    required this.experiencePage,
    this.hasPremiumAccess = false,
    this.guided = false,
    this.elapsedClock,
  });

  final NovaSettings settings;
  final NovaSound sound;
  final DailyPausePick pick;

  /// Durée choisie (1/3/5 min en production).
  final Duration sessionDuration;

  /// Page de l'expérience tirée, construite par l'appelant.
  final Widget experiencePage;

  /// Ambiance Premium audible si vrai.
  final bool hasPremiumAccess;

  /// Première pause guidée (onboarding) : invitation douce affichée.
  final bool guided;

  /// Horloge monotone injectable pour les tests ; défaut [Stopwatch].
  final Duration Function()? elapsedClock;

  @override
  State<PauseSessionPage> createState() => _PauseSessionPageState();
}

class _PauseSessionPageState extends State<PauseSessionPage> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;
  _SessionPhase _phase = _SessionPhase.running;
  bool _minutesRecorded = false;
  bool _doneMarked = false;
  bool _ambienceStarted = false;

  Duration get _elapsed => widget.elapsedClock?.call() ?? _stopwatch.elapsed;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      if (_phase == _SessionPhase.running) {
        if (_elapsed >= widget.sessionDuration) {
          _complete();
        } else {
          setState(() {});
        }
      } else if (_phase == _SessionPhase.continued &&
          !_doneMarked &&
          isPauseCompleted(
            elapsed: _elapsed,
            chosen: widget.sessionDuration,
          )) {
        // Rester après une fin partielle peut encore compléter la
        // pause : la série compte, sans double comptage.
        _markDone();
        setState(() {});
      }
    });
    if (widget.hasPremiumAccess) {
      for (final ambience in PremiumAmbience.values) {
        if (ambience.name == widget.pick.ambience) {
          _ambienceStarted = true;
          unawaited(
            widget.sound.playAmbience(
              ambience,
              volume: widget.settings.ambienceVolume,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _stopwatch.stop();
    if (_ambienceStarted) {
      unawaited(widget.sound.stopAmbience());
    }
    super.dispose();
  }

  bool get _isCompleted => isPauseCompleted(
        elapsed: _elapsed,
        chosen: widget.sessionDuration,
      );

  /// « Pause faite » + série, une seule fois (§4.4).
  void _markDone() {
    if (_doneMarked) return;
    _doneMarked = true;
    unawaited(widget.settings.completeDailyPause(widget.pick.ordinal));
  }

  /// Durée écoulée : fondu doux, son feutré, jamais d'alarme.
  void _complete() {
    _markDone();
    unawaited(widget.sound.play('chime'));
    novaHaptic(widget.settings);
    if (mounted) setState(() => _phase = _SessionPhase.completed);
  }

  /// Fin manuelle (« Terminer ») : complétée si ≥ 60 %, sinon note
  /// calme avec choix de continuer ou de partir.
  void _finishManually() {
    if (_isCompleted) _markDone();
    setState(
      () => _phase =
          _isCompleted ? _SessionPhase.completed : _SessionPhase.partial,
    );
  }

  /// Départ : minutes dans les statistiques existantes (une seule
  /// fois, durée réelle totale), complétion si la règle §4.4 est
  /// remplie — y compris en repartant par le bouton retour après
  /// 60 %. Refaire une pause déjà faite ne compte pas double : la
  /// règle de série ignore une complétion déjà enregistrée.
  void _leave() {
    if (_isCompleted) _markDone();
    if (!_minutesRecorded) {
      _minutesRecorded = true;
      unawaited(
        widget.settings.recordSession(
          widget.pick.experience,
          _elapsed.inSeconds,
        ),
      );
    }
    Navigator.of(context).pop();
  }

  String _formatRemaining(Duration remaining) {
    final totalSeconds = remaining.inSeconds.clamp(0, 5999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.settings.strings;
    final elapsed = _elapsed;
    final remaining = widget.sessionDuration - elapsed;
    final progress = widget.sessionDuration.inMilliseconds == 0
        ? 1.0
        : (elapsed.inMilliseconds / widget.sessionDuration.inMilliseconds)
            .clamp(0.0, 1.0);
    final ended =
        _phase == _SessionPhase.completed || _phase == _SessionPhase.partial;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        body: Column(
          children: <Widget>[
            Expanded(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(child: widget.experiencePage),
                  // Fondu de fin : un voile nuit qui monte doucement
                  // sur l'expérience, sans la masquer brutalement.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: ended ? 0.45 : 0,
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOut,
                        child: const ColoredBox(color: NovaColors.deepNavy),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 16),
                child: ended
                    ? _endCard(context)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (widget.guided &&
                              _phase == _SessionPhase.running) ...<Widget>[
                            Text(
                              s.t('pause.guidedHint'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: <Widget>[
                              Icon(
                                _phase == _SessionPhase.continued
                                    ? Icons.check_circle_rounded
                                    : Icons.timer_outlined,
                                size: 20,
                                color: NovaColors.cyan,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _phase == _SessionPhase.continued &&
                                          _doneMarked
                                      ? s.t('pause.doneToday')
                                      : '${_formatRemaining(remaining)} '
                                          '${s.t('pause.remaining')}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              FilledButton(
                                onPressed: _phase == _SessionPhase.continued
                                    ? _leave
                                    : _finishManually,
                                child: Text(s.t('pause.finish')),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: _phase == _SessionPhase.continued
                                  ? 1
                                  : progress,
                              minHeight: 6,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHigh,
                              color: NovaColors.cyan,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _endCard(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.settings.strings;
    final completed = _phase == _SessionPhase.completed;
    final display = widget.settings.streak.displayFor(widget.pick.ordinal);
    return GlassCard(
      borderColor: NovaColors.gold.withValues(alpha: 0.55),
      padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                completed ? Icons.check_circle_rounded : Icons.spa_rounded,
                size: 28,
                color: completed ? NovaColors.cyan : NovaColors.gold,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      completed
                          ? s.t('pause.completedTitle')
                          : s.t('pause.title'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      completed
                          ? '${s.t('pause.completedBody')} '
                              '${s.t('pause.streak')} : ${display.length} '
                              '${display.length == 1 ? s.t('pause.streakDay') : s.t('pause.streakDays')}.'
                          : s.t('pause.partialNote'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final home = FilledButton(
                onPressed: _leave,
                child: Text(s.t('pause.backHome')),
              );
              final stay = OutlinedButton(
                onPressed: () =>
                    setState(() => _phase = _SessionPhase.continued),
                child: Text(s.t('pause.continueFree')),
              );
              if (constraints.maxWidth < 340) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    home,
                    const SizedBox(height: 10),
                    stay,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: home),
                  const SizedBox(width: 12),
                  Expanded(child: stay),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
