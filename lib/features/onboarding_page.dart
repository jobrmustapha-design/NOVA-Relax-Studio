import 'dart:async';

import 'package:flutter/material.dart';

import '../business/premium_features.dart';
import '../core/experience.dart';
import '../core/nova_theme.dart';
import '../core/ritual.dart';
import '../core/settings.dart';
import '../core/widgets.dart';

/// Onboarding 90 s (Phase 0 bloc 3, plan v2 §2.1/§6.3/§6.4) :
/// objectif, moment, durée — stockés localement, jamais transmis —
/// puis première pause immédiate guidée. Passable à chaque étape,
/// aucun paywall avant la valeur, aucun consentement anticipé
/// (Firebase est le bloc 8 ; la séquence UMP existante est inchangée).
/// Affiché une seule fois (persisté dans [NovaSettings]).
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.settings,
    required this.onDone,
    this.initialStep = 0,
  });

  final NovaSettings settings;

  /// Choix terminés (ou onboarding passé si [startNow] est faux et
  /// les valeurs sont les défauts) : l'appelant persiste via
  /// [NovaSettings.completeOnboarding] et lance éventuellement la
  /// première pause guidée.
  final void Function({
    required RitualGoal goal,
    required RitualMoment moment,
    required int durationMinutes,
    required bool startNow,
  }) onDone;

  /// Étape initiale, pour les captures et tests (0..3).
  final int initialStep;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late int _step = widget.initialStep.clamp(0, 3);
  late RitualGoal _goal = widget.settings.goal;
  late RitualMoment _moment = widget.settings.moment;
  late int _duration = widget.settings.durationMinutes;

  void _finish({required bool startNow}) {
    widget.onDone(
      goal: _goal,
      moment: _moment,
      durationMinutes: _duration,
      startNow: startNow,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.settings.strings;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 32),
              children: <Widget>[
                Row(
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
                      child: Text(
                        'NOVA',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.4,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _finish(startNow: false),
                      child: Text(s.t('onboarding.skip')),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Progression : 4 étapes, jamais de compte à rebours.
                Row(
                  children: <Widget>[
                    for (var i = 0; i < 4; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: i <= _step
                                ? NovaColors.cyan
                                : theme.colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                if (_step == 0) ..._goalStep(context),
                if (_step == 1) ..._momentStep(context),
                if (_step == 2) ..._durationStep(context),
                if (_step == 3) ..._readyStep(context),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 16,
                      color: NovaColors.gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t('onboarding.localNote'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String title, String body) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _optionCard({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        final theme = Theme.of(context);
        return GlassCard(
          onTap: onTap,
          borderColor: selected ? NovaColors.cyan.withValues(alpha: 0.8) : null,
          padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 16),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: selected
                        ? const <Color>[NovaColors.navy, NovaColors.cyan]
                        : <Color>[
                            theme.colorScheme.surfaceContainerHigh,
                            theme.colorScheme.surfaceContainerHigh,
                          ],
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  color: selected
                      ? Colors.white
                      : theme.colorScheme.onSurfaceVariant,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected
                    ? NovaColors.cyan
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _navButtons(BuildContext context) {
    final s = widget.settings.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => setState(() => _step += 1),
          child: Text(s.t('onboarding.next')),
        ),
        if (_step > 0) ...<Widget>[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _step -= 1),
            child: Text(s.t('onboarding.back')),
          ),
        ],
      ],
    );
  }

  List<Widget> _goalStep(BuildContext context) {
    final s = widget.settings.strings;
    const icons = <RitualGoal, IconData>{
      RitualGoal.sleep: Icons.bedtime_rounded,
      RitualGoal.stress: Icons.spa_rounded,
      RitualGoal.focus: Icons.center_focus_strong_rounded,
      RitualGoal.pause: Icons.self_improvement_rounded,
    };
    return <Widget>[
      // Premier écran : choix de langue visible EN/FR/AR, pré-sélectionné
      // sur la langue du téléphone, persisté dès le tap. Changer de
      // langue retraduit tout l'onboarding immédiatement (RTL compris).
      Text(
        s.t('onboarding.languageTitle'),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
      ),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          for (final (code, label) in const <(String, String)>[
            ('en', 'English'),
            ('fr', 'Français'),
            ('ar', 'العربية'),
          ]) ...<Widget>[
            if (code != 'en') const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                showCheckmark: false,
                label: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, softWrap: false),
                  ),
                ),
                selected: widget.settings.language == code,
                onSelected: (_) {
                  unawaited(widget.settings.setLanguage(code));
                },
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 24),
      _title(
        context,
        s.t('onboarding.welcomeTitle'),
        s.t('onboarding.welcomeBody'),
      ),
      Text(
        s.t('onboarding.goalTitle'),
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
      ),
      const SizedBox(height: 14),
      for (final goal in RitualGoal.values) ...<Widget>[
        _optionCard(
          icon: icons[goal]!,
          title: s.t('goal.${goal.name}'),
          subtitle: s.t('goal.${goal.name}.desc'),
          selected: _goal == goal,
          onTap: () => setState(() => _goal = goal),
        ),
        const SizedBox(height: 12),
      ],
      _navButtons(context),
    ];
  }

  List<Widget> _momentStep(BuildContext context) {
    final s = widget.settings.strings;
    const icons = <RitualMoment, IconData>{
      RitualMoment.morning: Icons.wb_sunny_rounded,
      RitualMoment.daytime: Icons.light_mode_rounded,
      RitualMoment.evening: Icons.nights_stay_rounded,
    };
    return <Widget>[
      _title(
        context,
        s.t('onboarding.momentTitle'),
        s.t('pause.subtitle'),
      ),
      for (final moment in RitualMoment.values) ...<Widget>[
        _optionCard(
          icon: icons[moment]!,
          title: s.t('moment.${moment.name}'),
          selected: _moment == moment,
          onTap: () => setState(() => _moment = moment),
        ),
        const SizedBox(height: 12),
      ],
      _navButtons(context),
    ];
  }

  List<Widget> _durationStep(BuildContext context) {
    final s = widget.settings.strings;
    final options = <(int, String)>[
      (1, s.t('oneMinute')),
      (3, s.t('threeMinutes')),
      (5, s.t('fiveMinutes')),
    ];
    return <Widget>[
      _title(
        context,
        s.t('onboarding.durationTitle'),
        s.t('pause.guidedHint'),
      ),
      for (final (minutes, label) in options) ...<Widget>[
        _optionCard(
          icon: Icons.timer_outlined,
          title: label,
          selected: _duration == minutes,
          onTap: () => setState(() => _duration = minutes),
        ),
        const SizedBox(height: 12),
      ],
      _navButtons(context),
    ];
  }

  List<Widget> _readyStep(BuildContext context) {
    final s = widget.settings.strings;
    final pick = chooseDailyPause(
      ordinal: todayOrdinal(),
      goal: _goal,
      moment: _moment,
      history: widget.settings.pauseHistory,
      // Onboarding gratuit : première pause parmi les 5 gratuites.
      allowedExperiences: kFreeExperiences.toSet(),
    );
    final info = experienceById(pick.experience);
    return <Widget>[
      _title(
        context,
        s.t('onboarding.readyTitle'),
        s.t('onboarding.readyBody'),
      ),
      GlassCard(
        borderColor: NovaColors.gold.withValues(alpha: 0.55),
        padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 20, 20),
        child: Row(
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
                    s.t('pause.title'),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: NovaColors.gold,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.expName(info.id),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.t('goal.${_goal.name}')} · '
                    '${s.t('moment.${_moment.name}')} · '
                    '${switch (_duration) {
                      1 => s.t('oneMinute'),
                      5 => s.t('fiveMinutes'),
                      _ => s.t('threeMinutes'),
                    }}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: () => _finish(startNow: true),
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(s.t('onboarding.startFirst')),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: () => _finish(startNow: false),
        child: Text(s.t('onboarding.later')),
      ),
    ];
  }
}
