import 'package:flutter/material.dart';

import '../core/experience.dart';
import '../core/l10n.dart';
import '../core/motion.dart';
import '../core/nova_theme.dart';
import '../core/widgets.dart';

/// Guided programs: curated sequences chaining the existing experiences.
///
/// The data ([kGuidedPrograms]) is real and complete — three programs,
/// each an ordered list of steps with a suggested duration and a
/// localised guidance line (`program.<id>.step<n>.guide`). [ProgramsPage]
/// renders them and delegates navigation to the integrator through
/// `onOpenExperience`, so the page itself owns no routing and no billing.
///
/// Locking is equally delegated: the integrator passes `isPremium`
/// (Premium subscription/lifetime only — see
/// `business/premium_features.dart`) and `onLockedTap` (open the premium
/// sheet / rewarded flow). When locked, steps cannot be opened and any
/// tap on a program or its button routes to `onLockedTap`.

/// The three guided programs.
enum GuidedProgramId {
  /// Wind down toward sleep: breathe, drift, float, settle.
  sleep,

  /// Slow the breath down, then keep it slow.
  breathing,

  /// Gentle attention training, one calm task at a time.
  focus,
}

/// One step of a guided program: an existing experience, a suggested
/// duration and a guidance line shown before opening it.
class ProgramStep {
  const ProgramStep({
    required this.experienceId,
    required this.duration,
    required this.guidanceKey,
  });

  /// Experience opened when the step is tapped.
  final ExperienceId experienceId;

  /// Suggested time to stay in this step (guidance, not a hard timer:
  /// the user leaves the experience whenever they like).
  final Duration duration;

  /// l10n key of the guidance line, e.g. `program.sleep.step1.guide`.
  final String guidanceKey;
}

/// A guided program: an ordered chain of [ProgramStep]s.
class GuidedProgram {
  const GuidedProgram({
    required this.id,
    required this.icon,
    required this.color,
    required this.steps,
  });

  final GuidedProgramId id;
  final IconData icon;

  /// Accent colour of the program header orb.
  final Color color;

  /// Ordered steps; never empty.
  final List<ProgramStep> steps;

  /// l10n key of the localised title, e.g. `program.sleep.title`.
  String get titleKey => 'program.${id.name}.title';

  /// l10n key of the localised description.
  String get descKey => 'program.${id.name}.desc';

  /// Sum of the suggested step durations.
  Duration get totalDuration =>
      steps.fold(Duration.zero, (sum, step) => sum + step.duration);

  /// Experience opened by the program's start button (first step).
  ExperienceId get firstExperience => steps.first.experienceId;
}

/// All guided programs, in display order. Premium content: the five free
/// experiences themselves stay free, only these curated sequences lock.
const List<GuidedProgram> kGuidedPrograms = <GuidedProgram>[
  GuidedProgram(
    id: GuidedProgramId.sleep,
    icon: Icons.nightlight_round,
    color: Color(0xFFD4B9F5),
    steps: <ProgramStep>[
      ProgramStep(
        experienceId: ExperienceId.breathingGlow,
        duration: Duration(minutes: 3),
        guidanceKey: 'program.sleep.step1.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.liquidFlow,
        duration: Duration(minutes: 3),
        guidanceKey: 'program.sleep.step2.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.starDrift,
        duration: Duration(minutes: 4),
        guidanceKey: 'program.sleep.step3.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.rippleTouch,
        duration: Duration(minutes: 2),
        guidanceKey: 'program.sleep.step4.guide',
      ),
    ],
  ),
  GuidedProgram(
    id: GuidedProgramId.breathing,
    icon: Icons.air_rounded,
    color: Color(0xFF77D8C2),
    steps: <ProgramStep>[
      ProgramStep(
        experienceId: ExperienceId.breathingGlow,
        duration: Duration(minutes: 4),
        guidanceKey: 'program.breathing.step1.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.rippleTouch,
        duration: Duration(minutes: 2),
        guidanceKey: 'program.breathing.step2.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.orbit,
        duration: Duration(minutes: 3),
        guidanceKey: 'program.breathing.step3.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.breathingGlow,
        duration: Duration(minutes: 2),
        guidanceKey: 'program.breathing.step4.guide',
      ),
    ],
  ),
  GuidedProgram(
    id: GuidedProgramId.focus,
    icon: Icons.center_focus_strong_rounded,
    color: Color(0xFF8FC8F0),
    steps: <ProgramStep>[
      ProgramStep(
        experienceId: ExperienceId.quietPatterns,
        duration: Duration(minutes: 3),
        guidanceKey: 'program.focus.step1.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.colorMatch,
        duration: Duration(minutes: 3),
        guidanceKey: 'program.focus.step2.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.pebbleStack,
        duration: Duration(minutes: 3),
        guidanceKey: 'program.focus.step3.guide',
      ),
      ProgramStep(
        experienceId: ExperienceId.zenGarden,
        duration: Duration(minutes: 2),
        guidanceKey: 'program.focus.step4.guide',
      ),
    ],
  ),
];

/// Looks up a guided program by [id]. Never throws.
GuidedProgram guidedProgramById(GuidedProgramId id) =>
    kGuidedPrograms.firstWhere((program) => program.id == id);

/// Page listing the guided programs and launching their steps.
///
/// The integrator supplies localisation ([strings]), the resolved
/// premium state ([isPremium]: Premium level only:
/// neither the prepared experiences-unlock nor a rewarded preview
/// opens programs),
/// navigation ([onOpenExperience]) and the locked-state action
/// ([onLockedTap], e.g. opening the premium sheet). Directionality
/// (RTL for Arabic) is inherited from the surrounding app, as on the
/// other pages.
class ProgramsPage extends StatelessWidget {
  const ProgramsPage({
    super.key,
    required this.strings,
    required this.isPremium,
    required this.onOpenExperience,
    this.onLockedTap,
    this.reducedMotion = false,
  });

  /// Localised strings for the current language.
  final S strings;

  /// True when premium content is unlocked (purchase or temporary
  /// Premium level).
  final bool isPremium;

  /// Opens the experience of the tapped step (or of a program's first
  /// step for its start button). Only called when [isPremium] is true.
  final ValueChanged<ExperienceId> onOpenExperience;

  /// Called when a locked program, step or button is tapped. When null,
  /// locked buttons are disabled and locked cards are inert.
  final VoidCallback? onLockedTap;

  /// Calmer entrance animations, mirroring the settings preference.
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('program.title'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 32),
              children: <Widget>[
                FadeSlideIn(
                  reducedMotion: reducedMotion,
                  child: Text(
                    s.t('program.subtitle'),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (!isPremium) ...<Widget>[
                  const SizedBox(height: 20),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    reducedMotion: reducedMotion,
                    child: _buildLockedBanner(context),
                  ),
                ],
                for (var i = 0; i < kGuidedPrograms.length; i++) ...<Widget>[
                  const SizedBox(height: 20),
                  FadeSlideIn(
                    delay: Duration(milliseconds: 60 * (i + 1)),
                    reducedMotion: reducedMotion,
                    child: _ProgramCard(
                      program: kGuidedPrograms[i],
                      strings: s,
                      isPremium: isPremium,
                      onOpenExperience: onOpenExperience,
                      onLockedTap: onLockedTap,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Honest locked-state banner: programs are premium, the five free
  /// experiences themselves remain free.
  Widget _buildLockedBanner(BuildContext context) {
    final theme = Theme.of(context);
    final s = strings;
    return GlassCard(
      borderColor: NovaColors.gold.withValues(alpha: 0.45),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.lock_rounded, color: NovaColors.gold, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s.t('premium.locked'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  s.t('premium.freeNote'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onLockedTap,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(s.t('premium.unlock')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One program card: header, description, ordered steps, start button.
class _ProgramCard extends StatelessWidget {
  const _ProgramCard({
    required this.program,
    required this.strings,
    required this.isPremium,
    required this.onOpenExperience,
    required this.onLockedTap,
  });

  final GuidedProgram program;
  final S strings;
  final bool isPremium;
  final ValueChanged<ExperienceId> onOpenExperience;
  final VoidCallback? onLockedTap;

  String _minutes(Duration duration) =>
      '${duration.inMinutes} ${strings.t('minutes')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = strings;
    final locked = !isPremium;

    return GlassCard(
      // Locked: the whole card routes to the premium action. Unlocked:
      // only the step rows and the start button are tappable.
      onTap: locked ? onLockedTap : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              GradientOrb(color: program.color, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        s.t(program.titleKey),
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_minutes(program.totalDuration)}'
                      ' · ${program.steps.length} ${s.t('program.steps')}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (locked)
                Icon(
                  Icons.lock_rounded,
                  color: NovaColors.gold,
                  semanticLabel: s.t('premium.locked'),
                )
              else
                Icon(program.icon, color: program.color),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            s.t(program.descKey),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < program.steps.length; i++)
            _StepRow(
              index: i,
              step: program.steps[i],
              strings: s,
              locked: locked,
              minutesLabel: _minutes(program.steps[i].duration),
              onTap: locked
                  ? onLockedTap
                  : () => onOpenExperience(program.steps[i].experienceId),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: locked
                ? onLockedTap
                : () => onOpenExperience(program.firstExperience),
            icon: Icon(
              locked ? Icons.lock_rounded : Icons.play_arrow_rounded,
            ),
            label: Text(
              locked ? s.t('premium.unlock') : s.t('program.start'),
            ),
          ),
        ],
      ),
    );
  }
}

/// One step row: number, experience name, guidance, suggested duration.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.strings,
    required this.locked,
    required this.minutesLabel,
    required this.onTap,
  });

  final int index;
  final ProgramStep step;
  final S strings;
  final bool locked;
  final String minutesLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final info = experienceById(step.experienceId);

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: info.color.withValues(alpha: locked ? 0.18 : 0.30),
              border: Border.all(
                color: info.color.withValues(alpha: locked ? 0.35 : 0.65),
              ),
            ),
            child: Text(
              '${index + 1}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(info.icon, size: 18, color: info.color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        strings.expName(step.experienceId),
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      minutesLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  strings.t(step.guidanceKey),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            locked
                ? Icons.lock_outline_rounded
                : (Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded),
            color: scheme.onSurfaceVariant,
            size: 20,
          ),
        ],
      ),
    );

    return Opacity(
      opacity: locked ? 0.72 : 1,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: content,
          ),
        ),
      ),
    );
  }
}
