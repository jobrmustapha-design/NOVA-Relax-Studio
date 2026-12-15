import 'dart:async';

import 'package:flutter/material.dart';

import '../core/motion.dart';
import '../core/nova_theme.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import '../core/premium_themes.dart';
import '../core/ritual.dart';
import '../core/widgets.dart';

/// Settings for NOVA Relax Studio.
///
/// Everything is a local preference: no account, no network, no system
/// notification is scheduled (the gentle reminder is only a stored
/// preference, and its subtitle says so honestly via l10n).
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    this.sound,
    this.isPremium = false,
    this.onOpenPremium,
    this.onPrivacyOptions,
  });

  final NovaSettings settings;
  final NovaSound? sound;

  /// Premium level (themes and ambiences); unlock and preview do not open them.
  final bool isPremium;
  final VoidCallback? onOpenPremium;
  final VoidCallback? onPrivacyOptions;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final s = settings.strings;
        final reduced = settings.reducedMotion;
        return Scaffold(
          appBar: AppBar(title: Text(s.t('settings'))),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    20,
                    16,
                    20,
                    32,
                  ),
                  children: <Widget>[
                    FadeSlideIn(
                      reducedMotion: reduced,
                      child: _buildAppearance(context),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 60),
                      reducedMotion: reduced,
                      child: _buildLanguage(context),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 120),
                      reducedMotion: reduced,
                      child: _buildPreferences(context),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 135),
                      reducedMotion: reduced,
                      child: _buildRitual(context),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 150),
                      reducedMotion: reduced,
                      child: _buildPremium(context),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 180),
                      reducedMotion: reduced,
                      child: _buildAbout(context),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 240),
                      reducedMotion: reduced,
                      child: _buildClearData(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppearance(BuildContext context) {
    final s = settings.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(title: s.t('appearance')),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: true,
              icon: const Icon(Icons.dark_mode_rounded),
              label: Text(s.t('darkMode')),
            ),
            ButtonSegment<bool>(
              value: false,
              icon: const Icon(Icons.light_mode_rounded),
              label: Text(s.t('lightMode')),
            ),
          ],
          selected: <bool>{settings.dark},
          onSelectionChanged: (selection) {
            novaHaptic(settings);
            unawaited(settings.setDark(selection.first));
          },
        ),
      ],
    );
  }

  Widget _buildLanguage(BuildContext context) {
    final s = settings.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(title: s.t('language')),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'en', label: Text('EN')),
            ButtonSegment<String>(value: 'fr', label: Text('FR')),
            ButtonSegment<String>(value: 'ar', label: Text('AR')),
          ],
          selected: <String>{settings.language},
          onSelectionChanged: (selection) {
            novaHaptic(settings);
            unawaited(settings.setLanguage(selection.first));
          },
        ),
      ],
    );
  }

  Widget _buildPreferences(BuildContext context) {
    final s = settings.strings;
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: <Widget>[
          SwitchListTile(
            secondary: const Icon(
              Icons.volume_up_rounded,
              color: NovaColors.cyan,
            ),
            title: Text(s.t('sound')),
            subtitle: Text(s.t('soundSub')),
            value: settings.sound,
            onChanged: (value) {
              novaHaptic(settings);
              unawaited(settings.setSound(value));
            },
          ),
          const Divider(height: 1, indent: 20, endIndent: 20),
          SwitchListTile(
            secondary: const Icon(
              Icons.vibration_rounded,
              color: NovaColors.cyan,
            ),
            title: Text(s.t('haptics')),
            subtitle: Text(s.t('hapticsSub')),
            value: settings.haptics,
            onChanged: (value) {
              // Haptic before toggling off, after toggling on would
              // need the new value; the current value is the honest one.
              novaHaptic(settings);
              unawaited(settings.setHaptics(value));
            },
          ),
          const Divider(height: 1, indent: 20, endIndent: 20),
          SwitchListTile(
            secondary: const Icon(
              Icons.motion_photos_off_rounded,
              color: NovaColors.cyan,
            ),
            title: Text(s.t('reducedMotion')),
            subtitle: Text(s.t('reducedMotionSub')),
            value: settings.reducedMotion,
            onChanged: (value) {
              novaHaptic(settings);
              unawaited(settings.setReducedMotion(value));
            },
          ),
          const Divider(height: 1, indent: 20, endIndent: 20),
          SwitchListTile(
            secondary: const Icon(
              Icons.notifications_none_rounded,
              color: NovaColors.gold,
            ),
            title: Text(s.t('gentleReminder')),
            // Honest subtitle from l10n, always visible: local
            // preference only, no system notification is scheduled.
            subtitle: Text(s.t('reminderSub')),
            value: settings.reminder,
            onChanged: (value) {
              novaHaptic(settings);
              unawaited(settings.setReminder(value));
            },
          ),
          const Divider(height: 1, indent: 20, endIndent: 20),
          ListTile(
            leading: const Icon(
              Icons.cloud_off_rounded,
              color: NovaColors.cyan,
            ),
            title: Text(s.t('offline')),
            subtitle: Text(s.t('offlineSub')),
            trailing: const Icon(
              Icons.check_circle_rounded,
              color: NovaColors.cyan,
            ),
          ),
        ],
      ),
    );
  }

  /// Préférences du rituel (blocs 1-3) : objectif, moment, durée,
  /// stockés localement, jamais transmis (§6.3). La perte de la
  /// série en cas de réinstallation est annoncée ici (§4.4).
  Widget _buildRitual(BuildContext context) {
    final theme = Theme.of(context);
    final s = settings.strings;
    Widget label(String text) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              text,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        );
    Widget chips<T>({
      required List<(T, String)> options,
      required T selected,
      required void Function(T) onSelected,
    }) =>
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              for (final (value, text) in options)
                ChoiceChip(
                  label: Text(text),
                  selected: selected == value,
                  onSelected: (_) {
                    novaHaptic(settings);
                    onSelected(value);
                  },
                ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          title: s.t('settings.ritualTitle'),
          subtitle: s.t('settings.ritualBody'),
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              label(s.t('onboarding.goalTitle')),
              chips<RitualGoal>(
                options: <(RitualGoal, String)>[
                  for (final goal in RitualGoal.values)
                    (goal, s.t('goal.${goal.name}')),
                ],
                selected: settings.goal,
                onSelected: (goal) => unawaited(settings.setGoal(goal)),
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
              label(s.t('onboarding.momentTitle')),
              chips<RitualMoment>(
                options: <(RitualMoment, String)>[
                  for (final moment in RitualMoment.values)
                    (moment, s.t('moment.${moment.name}')),
                ],
                selected: settings.moment,
                onSelected: (moment) => unawaited(settings.setMoment(moment)),
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
              label(s.t('onboarding.durationTitle')),
              chips<int>(
                options: <(int, String)>[
                  (1, s.t('oneMinute')),
                  (3, s.t('threeMinutes')),
                  (5, s.t('fiveMinutes')),
                ],
                selected: settings.durationMinutes,
                onSelected: (minutes) =>
                    unawaited(settings.setDurationMinutes(minutes)),
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: NovaColors.gold,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('settings.ritualLocalNote'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPremium(BuildContext context) {
    final theme = Theme.of(context);
    final s = settings.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(title: s.t('settings.premium')),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(
                  Icons.workspace_premium_rounded,
                  color: NovaColors.gold,
                ),
                title: Text(s.t('paywall.title')),
                subtitle: Text(
                  isPremium ? s.t('paywall.current') : s.t('premium.freeNote'),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenPremium,
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    s.t('premium.themes'),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    ChoiceChip(
                      label: const Text('NOVA'),
                      selected: settings.premiumTheme == null,
                      onSelected: (_) =>
                          unawaited(settings.setPremiumTheme(null)),
                    ),
                    for (final palette in kPremiumThemes)
                      ChoiceChip(
                        avatar: Icon(
                          isPremium ? palette.icon : Icons.lock_outline_rounded,
                          size: 18,
                        ),
                        label: Text(s.t(palette.nameKey)),
                        selected: settings.premiumTheme == palette.id.name,
                        onSelected: (_) {
                          if (!isPremium) {
                            onOpenPremium?.call();
                            return;
                          }
                          novaHaptic(settings);
                          unawaited(
                            settings.setPremiumTheme(palette.id.name),
                          );
                        },
                      ),
                  ],
                ),
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    s.t('ambience.title'),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    ChoiceChip(
                      label: Text(s.t('ambience.off')),
                      selected: settings.ambience == null,
                      onSelected: (_) {
                        unawaited(settings.setAmbience(null));
                        unawaited(sound?.stopAmbience() ?? Future.value());
                      },
                    ),
                    for (final ambience in PremiumAmbience.values)
                      ChoiceChip(
                        avatar: Icon(
                          isPremium
                              ? Icons.graphic_eq_rounded
                              : Icons.lock_outline_rounded,
                          size: 18,
                        ),
                        label: Text(s.t('ambience.${ambience.name}')),
                        selected: settings.ambience == ambience.name,
                        onSelected: (_) {
                          if (!isPremium) {
                            onOpenPremium?.call();
                            return;
                          }
                          novaHaptic(settings);
                          unawaited(settings.setAmbience(ambience.name));
                          unawaited(
                            sound?.playAmbience(
                                  ambience,
                                  volume: settings.ambienceVolume,
                                ) ??
                                Future.value(),
                          );
                        },
                      ),
                  ],
                ),
              ),
              if (isPremium && settings.ambience != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 10),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.volume_down_rounded, size: 20),
                      Expanded(
                        child: Slider(
                          value: settings.ambienceVolume,
                          semanticFormatterCallback: (v) =>
                              '${s.t('ambience.volume')} ${(v * 100).round()}%',
                          onChanged: (v) {
                            unawaited(settings.setAmbienceVolume(v));
                            unawaited(
                              sound?.setAmbienceVolume(v) ?? Future.value(),
                            );
                          },
                        ),
                      ),
                      const Icon(Icons.volume_up_rounded, size: 20),
                    ],
                  ),
                ),
              if (onPrivacyOptions != null) ...<Widget>[
                const Divider(height: 1, indent: 20, endIndent: 20),
                ListTile(
                  leading: const Icon(
                    Icons.privacy_tip_outlined,
                    color: NovaColors.cyan,
                  ),
                  title: Text(s.t('ads.consentTitle')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onPrivacyOptions,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAbout(BuildContext context) {
    final theme = Theme.of(context);
    final s = settings.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(title: s.t('about')),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(
                  Icons.auto_awesome_rounded,
                  color: NovaColors.gold,
                ),
                title: const Text('NOVA'),
                subtitle: Text(s.t('appTagline')),
                trailing: Text(
                  '${s.t('version')} 4.1.0',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
              ListTile(
                leading: const Icon(
                  Icons.lock_outline_rounded,
                  color: NovaColors.cyan,
                ),
                title: Text(
                  s.t('privacyNote'),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClearData(BuildContext context) {
    final theme = Theme.of(context);
    final s = settings.strings;
    return OutlinedButton.icon(
      onPressed: () => unawaited(_confirmClearData(context)),
      icon: const Icon(Icons.delete_outline_rounded),
      label: Text(s.t('clearData')),
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.colorScheme.error,
        side: BorderSide(
          color: theme.colorScheme.error.withValues(alpha: 0.6),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
    );
  }

  Future<void> _confirmClearData(BuildContext context) async {
    final s = settings.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_outline_rounded),
          title: Text(s.t('clearData')),
          content: Text(s.t('clearDataConfirm')),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(s.t('confirm')),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    await settings.clearAll();
    messenger.showSnackBar(SnackBar(content: Text(s.t('done'))));
  }
}
