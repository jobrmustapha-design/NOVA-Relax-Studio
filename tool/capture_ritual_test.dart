/// Harness de captures Phase 0 blocs 1-3 (pause du jour, série douce,
/// onboarding) — même méthode que `tool/capture_screens_test.dart` :
/// vraies polices (Roboto + MaterialIcons du SDK, Noto Sans Arabic du
/// système pour l'AR RTL), téléphone 390x844 @2x, thème sombre.
///
///   flutter test tool/capture_ritual_test.dart \
///     --dart-define=CAPTURE_DIR=/chemin/sortie
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/ritual.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:nova_relax_studio/core/sound.dart';
import 'package:nova_relax_studio/experiences/exp_breathing_glow.dart';
import 'package:nova_relax_studio/features/daily_pause.dart';
import 'package:nova_relax_studio/features/home_page.dart';
import 'package:nova_relax_studio/features/onboarding_page.dart';
import 'package:nova_relax_studio/features/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

final String _outDir = () {
  const defined = String.fromEnvironment('CAPTURE_DIR');
  if (defined.isNotEmpty) return defined;
  return Platform.environment['CAPTURE_DIR'] ?? 'build/captures-ritual';
}();

const Size _logicalSize = Size(390, 844);
const double _ratio = 2;

Directory _materialFontsDir() {
  final candidates = <String>[];
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) {
    candidates.add('$root/bin/cache/artifacts/material_fonts');
  }
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 10; i++) {
    candidates.add('${dir.path}/cache/artifacts/material_fonts');
    candidates.add('${dir.path}/bin/cache/artifacts/material_fonts');
    candidates.add('${dir.path}/artifacts/material_fonts');
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  for (final path in candidates) {
    if (File('$path/Roboto-Regular.ttf').existsSync()) {
      return Directory(path);
    }
  }
  throw StateError('Polices SDK introuvables (Roboto).');
}

Future<void> _loadRealFonts() async {
  final fonts = _materialFontsDir();
  Future<ByteData> bytes(String path) async {
    final data = await File(path).readAsBytes();
    return ByteData.view(data.buffer);
  }

  final roboto = FontLoader('Roboto');
  for (final name in const <String>[
    'Roboto-Light.ttf',
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ]) {
    roboto.addFont(bytes('${fonts.path}/$name'));
  }
  await roboto.load();

  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes('${fonts.path}/MaterialIcons-Regular.otf'));
  await icons.load();

  // Arabe : Noto Sans Arabic du système, si présente (sinon les
  // captures AR montreraient des glyphes manquants : on le signale).
  const arabicDir = '/usr/share/fonts/truetype/noto';
  if (File('$arabicDir/NotoSansArabic-Regular.ttf').existsSync()) {
    final arabic = FontLoader('Noto Sans Arabic');
    for (final name in const <String>[
      'NotoSansArabic-Regular.ttf',
      'NotoSansArabic-Medium.ttf',
      'NotoSansArabic-Bold.ttf',
    ]) {
      if (File('$arabicDir/$name').existsSync()) {
        arabic.addFont(bytes('$arabicDir/$name'));
      }
    }
    await arabic.load();
  } else {
    stdout.writeln('ATTENTION: Noto Sans Arabic absente, captures AR '
        'potentiellement en glyphes manquants.');
  }
}

ThemeData _captureTheme() {
  final base = NovaTheme.dark();
  TextStyle? roboto(TextStyle? style) => style?.copyWith(
        fontFamily: 'Roboto',
        fontFamilyFallback: const <String>['Noto Sans Arabic'],
      );
  WidgetStateProperty<TextStyle?>? robotoState(
    WidgetStateProperty<TextStyle?>? property,
  ) {
    if (property == null) return null;
    return WidgetStateProperty.resolveWith(
      (states) => roboto(property.resolve(states)),
    );
  }

  ButtonStyle? robotoButton(ButtonStyle? style) =>
      style?.copyWith(textStyle: robotoState(style.textStyle));

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Roboto',
      fontFamilyFallback: const <String>['Noto Sans Arabic'],
    ),
    primaryTextTheme: base.primaryTextTheme.apply(
      fontFamily: 'Roboto',
      fontFamilyFallback: const <String>['Noto Sans Arabic'],
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: robotoButton(base.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: robotoButton(base.outlinedButtonTheme.style),
    ),
    textButtonTheme: TextButtonThemeData(
      style: robotoButton(base.textButtonTheme.style),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle: roboto(base.chipTheme.labelStyle),
      secondaryLabelStyle: roboto(base.chipTheme.secondaryLabelStyle),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      hintStyle: roboto(base.inputDecorationTheme.hintStyle),
    ),
    listTileTheme: base.listTileTheme.copyWith(
      titleTextStyle: roboto(base.listTileTheme.titleTextStyle),
      subtitleTextStyle: roboto(base.listTileTheme.subtitleTextStyle),
    ),
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle: roboto(base.appBarTheme.titleTextStyle),
    ),
  );
}

Future<NovaSettings> _settings(
  String language, {
  RitualGoal goal = RitualGoal.stress,
  RitualMoment moment = RitualMoment.evening,
  int duration = 3,
  bool onboardingDone = true,
}) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final settings = await NovaSettings.load();
  settings
    ..dark = true
    ..language = language
    ..sound = false
    ..haptics = false
    ..reducedMotion = false
    ..goal = goal
    ..moment = moment
    ..durationMinutes = duration
    ..onboardingDone = onboardingDone
    ..favorites = <String>{ExperienceId.zenGarden.name}
    ..sessions = 7
    ..totalSeconds = 7 * 180
    ..lastExperience = ExperienceId.breathingGlow.name;
  return settings;
}

Future<void> _advance(WidgetTester tester, int milliseconds) async {
  var remaining = milliseconds;
  while (remaining > 0) {
    final step = remaining > 50 ? 50 : remaining;
    await tester.pump(Duration(milliseconds: step));
    remaining -= step;
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  await tester.pump();
  final exception = tester.takeException();
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync<Uint8List?>(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  });
  expect(bytes, isNotNull, reason: 'PNG non produit pour $fileName');
  expect(bytes!.length, greaterThan(5000));
  final dir = Directory(_outDir)..createSync(recursive: true);
  File('${dir.path}/$fileName').writeAsBytesSync(bytes);
  stdout.writeln('capture: $fileName (${bytes.length} o)');
  expect(exception, isNull,
      reason: 'Exception/overflow pendant $fileName : $exception');
}

Future<void> _pumpScreen(
  WidgetTester tester,
  GlobalKey boundaryKey,
  NovaSettings settings,
  Widget page,
) async {
  tester.view.physicalSize =
      Size(_logicalSize.width * _ratio, _logicalSize.height * _ratio);
  tester.view.devicePixelRatio = _ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _captureTheme(),
        locale: Locale(settings.language),
        builder: (context, child) => Directionality(
          textDirection:
              settings.strings.isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.noScaling),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        home: page,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadRealFonts();
    Directory(_outDir).createSync(recursive: true);
    stdout.writeln('captures rituel -> $_outDir');
  });

  // Onboarding FR, 4 étapes.
  for (var step = 0; step < 4; step++) {
    testWidgets('capture onboarding fr etape $step', (tester) async {
      final settings = await _settings('fr', onboardingDone: false);
      final boundaryKey = GlobalKey();
      await _pumpScreen(
        tester,
        boundaryKey,
        settings,
        OnboardingPage(
          settings: settings,
          initialStep: step,
          onDone: ({
            required goal,
            required moment,
            required durationMinutes,
            required startNow,
          }) {},
        ),
      );
      await _advance(tester, 700);
      await _capture(
        tester,
        boundaryKey,
        '0${step}_onboarding_fr_etape${step + 1}.png',
      );
    });
  }

  testWidgets('capture onboarding en etape 1', (tester) async {
    final settings = await _settings('en', onboardingDone: false);
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      OnboardingPage(
        settings: settings,
        onDone: ({
          required goal,
          required moment,
          required durationMinutes,
          required startNow,
        }) {},
      ),
    );
    await _advance(tester, 700);
    await _capture(tester, boundaryKey, '04_onboarding_en_etape1.png');
  });

  testWidgets('capture onboarding ar rtl etape 1', (tester) async {
    final settings = await _settings('ar', onboardingDone: false);
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      OnboardingPage(
        settings: settings,
        onDone: ({
          required goal,
          required moment,
          required durationMinutes,
          required startNow,
        }) {},
      ),
    );
    await _advance(tester, 700);
    await _capture(tester, boundaryKey, '05_onboarding_ar_rtl_etape1.png');
  });

  testWidgets('capture accueil fr pause du jour serie 4', (tester) async {
    final settings = await _settings('fr');
    final today = todayOrdinal();
    settings.streak = StreakState(
      segmentDates: <int>{today - 3, today - 2, today - 1},
      best: 6,
    );
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      HomePage(settings: settings, sound: sound, onOpen: (_) {}),
    );
    await _advance(tester, 1600);
    await _capture(tester, boundaryKey, '06_accueil_fr_pause_du_jour.png');
  });

  testWidgets('capture accueil fr fait aujourd hui grace', (tester) async {
    final settings = await _settings('fr');
    final today = todayOrdinal();
    // Hier manqué, grâce disponible, pause du jour déjà faite :
    // segment vivant avec grâce consommée hier.
    settings.streak = StreakState(
      segmentDates: <int>{today - 4, today - 3, today - 2, today},
      graceDates: <int>{today - 1},
      best: 4,
    );
    settings.pauseDoneOrdinal = today;
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      HomePage(settings: settings, sound: sound, onOpen: (_) {}),
    );
    await _advance(tester, 1600);
    await _capture(tester, boundaryKey, '07_accueil_fr_fait_aujourdhui.png');
  });

  testWidgets('capture accueil ar rtl pause du jour', (tester) async {
    final settings = await _settings('ar');
    final today = todayOrdinal();
    settings.streak = StreakState(
      segmentDates: <int>{today - 1, today},
      best: 2,
    );
    settings.pauseDoneOrdinal = today;
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      HomePage(settings: settings, sound: sound, onOpen: (_) {}),
    );
    await _advance(tester, 1600);
    await _capture(tester, boundaryKey, '08_accueil_ar_rtl_pause_du_jour.png');
  });

  testWidgets('capture session fr guidee minuteur', (tester) async {
    final settings = await _settings('fr');
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);
    final pick = DailyPausePick(
      ordinal: todayOrdinal(),
      experience: ExperienceId.breathingGlow,
      ambience: 'night',
    );
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      PauseSessionPage(
        settings: settings,
        sound: sound,
        pick: pick,
        sessionDuration: const Duration(minutes: 3),
        guided: true,
        elapsedClock: () => const Duration(seconds: 65),
        experiencePage:
            BreathingGlowExperience(settings: settings, sound: sound),
      ),
    );
    await _advance(tester, 1200);
    await tester.tapAt(const Offset(195, 420));
    await _advance(tester, 1800);
    await _capture(tester, boundaryKey, '09_session_fr_guidee.png');
  });

  testWidgets('capture session fr terminee fondu', (tester) async {
    final settings = await _settings('fr');
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);
    final today = todayOrdinal();
    settings.streak = StreakState(
      segmentDates: <int>{today - 2, today - 1},
      best: 2,
    );
    final pick = DailyPausePick(
      ordinal: today,
      experience: ExperienceId.breathingGlow,
      ambience: 'night',
    );
    var elapsed = const Duration(seconds: 30);
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      PauseSessionPage(
        settings: settings,
        sound: sound,
        pick: pick,
        sessionDuration: const Duration(seconds: 60),
        elapsedClock: () => elapsed,
        experiencePage:
            BreathingGlowExperience(settings: settings, sound: sound),
      ),
    );
    await _advance(tester, 900);
    elapsed = const Duration(seconds: 61);
    await _advance(tester, 1600);
    await _capture(tester, boundaryKey, '10_session_fr_terminee.png');
  });

  testWidgets('capture reglages fr rituel', (tester) async {
    final settings = await _settings('fr');
    final boundaryKey = GlobalKey();
    await _pumpScreen(
      tester,
      boundaryKey,
      settings,
      SettingsPage(settings: settings),
    );
    await _advance(tester, 900);
    await tester.scrollUntilVisible(
      find.text('Ma pause du jour'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await _advance(tester, 600);
    await _capture(tester, boundaryKey, '11_reglages_fr_rituel.png');
  });
}
