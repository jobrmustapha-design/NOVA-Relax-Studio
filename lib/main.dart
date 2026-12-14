import 'package:flutter/material.dart';

import 'core/experience.dart';
import 'core/motion.dart';
import 'core/nova_theme.dart';
import 'core/settings.dart';
import 'core/sound.dart';
import 'experiences/exp_breathing_glow.dart';
import 'experiences/exp_color_match.dart';
import 'experiences/exp_light_canvas.dart';
import 'experiences/exp_liquid_flow.dart';
import 'experiences/exp_orbit.dart';
import 'experiences/exp_pebble_stack.dart';
import 'experiences/exp_quiet_patterns.dart';
import 'experiences/exp_ripple_touch.dart';
import 'experiences/exp_slow_spin.dart';
import 'experiences/exp_soft_bubbles.dart';
import 'experiences/exp_star_drift.dart';
import 'experiences/exp_zen_garden.dart';
import 'features/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await NovaSettings.load();
  final sound = NovaSound()..enabled = settings.sound;
  await sound.init();
  runApp(NovaApp(settings: settings, sound: sound));
}

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

class NovaApp extends StatelessWidget {
  const NovaApp({super.key, required this.settings, required this.sound});

  final NovaSettings settings;
  final NovaSound sound;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        sound.enabled = settings.sound;
        return MaterialApp(
          title: 'NOVA Relax Studio',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          theme: NovaTheme.light(),
          darkTheme: NovaTheme.dark(),
          themeMode: settings.dark ? ThemeMode.dark : ThemeMode.light,
          locale: Locale(settings.language),
          builder: (context, child) {
            return Directionality(
              textDirection: settings.strings.isRtl
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: HomePage(
            settings: settings,
            sound: sound,
            onOpen: _open,
          ),
        );
      },
    );
  }

  Future<void> _open(ExperienceInfo info) async {
    final started = DateTime.now();
    await _navigatorKey.currentState?.push(
      novaRoute<void>(
        _pageFor(info),
        reducedMotion: settings.reducedMotion,
      ),
    );
    final seconds = DateTime.now().difference(started).inSeconds;
    await settings.recordSession(info.id, seconds);
  }

  Widget _pageFor(ExperienceInfo info) {
    switch (info.id) {
      case ExperienceId.liquidFlow:
        return LiquidFlowExperience(settings: settings, sound: sound);
      case ExperienceId.zenGarden:
        return ZenGardenExperience(settings: settings, sound: sound);
      case ExperienceId.softBubbles:
        return SoftBubblesExperience(settings: settings, sound: sound);
      case ExperienceId.lightCanvas:
        return LightCanvasExperience(settings: settings, sound: sound);
      case ExperienceId.orbit:
        return OrbitExperience(settings: settings, sound: sound);
      case ExperienceId.pebbleStack:
        return PebbleStackExperience(settings: settings, sound: sound);
      case ExperienceId.breathingGlow:
        return BreathingGlowExperience(settings: settings, sound: sound);
      case ExperienceId.starDrift:
        return StarDriftExperience(settings: settings, sound: sound);
      case ExperienceId.rippleTouch:
        return RippleTouchExperience(settings: settings, sound: sound);
      case ExperienceId.colorMatch:
        return ColorMatchExperience(settings: settings, sound: sound);
      case ExperienceId.slowSpin:
        return SlowSpinExperience(settings: settings, sound: sound);
      case ExperienceId.quietPatterns:
        return QuietPatternsExperience(settings: settings, sound: sound);
    }
  }
}
