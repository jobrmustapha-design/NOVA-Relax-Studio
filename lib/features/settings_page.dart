import 'dart:async';

import 'package:flutter/material.dart';

import '../core/motion.dart';
import '../core/nova_theme.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import '../core/widgets.dart';

/// Settings for NOVA Relax Studio.
///
/// Everything is a local preference: no account, no network, no system
/// notification is scheduled (the gentle reminder is only a stored
/// preference, and its subtitle says so honestly via l10n).
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.settings});

  final NovaSettings settings;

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
                  '${s.t('version')} 3.0.0',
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
