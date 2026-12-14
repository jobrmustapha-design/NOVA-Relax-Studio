/// Harness de captures d'écran NOVA Relax Studio (QA / fiches store).
///
/// Produit 13 PNG : l'accueil + les 12 expériences, en thème sombre,
/// en français, au format téléphone 390x844 @2x (780x1688 px), avec de
/// vraies polices (Roboto + MaterialIcons chargées depuis le SDK Flutter,
/// jamais les blocs Ahem des tests par défaut) et des interactions
/// simulées pour que chaque scène soit « vivante » (bulles montées,
/// ondulations en cours, galets empilés, respiration démarrée...).
///
/// Ce n'est pas un test de régression pixel : les scènes utilisent de
/// l'aléatoire non seedé, donc deux runs ne donnent pas des PNG
/// identiques. C'est un outil de production de captures vérifiables
/// (revue visuelle, fiches Google Play), pas un `matchesGoldenFile`.
///
/// Lancement (depuis la racine du projet) :
///
///   flutter test tool/capture_screens_test.dart
///
/// Paramètres (tous optionnels, via --dart-define ou variable d'env) :
///
///   flutter test tool/capture_screens_test.dart \
///     --dart-define=CAPTURE_DIR=/chemin/sortie \
///     --dart-define=CAPTURE_LANG=fr \
///     --dart-define=CAPTURE_THEME=dark
///
/// - CAPTURE_DIR   dossier de sortie (défaut : build/captures)
/// - CAPTURE_LANG  en | fr | ar        (défaut : fr)
/// - CAPTURE_THEME dark | light        (défaut : dark)
/// - CAPTURE_WIDTH / CAPTURE_HEIGHT    taille logique (défaut : 390x844)
/// - CAPTURE_RATIO pixel ratio         (défaut : 2)
/// - CAPTURE_FONT_DIR dossier material_fonts du SDK, si la détection
///   automatique échoue (voir _materialFontsDir).
///
/// Un seul écran : ajouter `--plain-name "capture liquidFlow"`.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:nova_relax_studio/core/sound.dart';
import 'package:nova_relax_studio/experiences/exp_breathing_glow.dart';
import 'package:nova_relax_studio/experiences/exp_color_match.dart';
import 'package:nova_relax_studio/experiences/exp_light_canvas.dart';
import 'package:nova_relax_studio/experiences/exp_liquid_flow.dart';
import 'package:nova_relax_studio/experiences/exp_orbit.dart';
import 'package:nova_relax_studio/experiences/exp_pebble_stack.dart';
import 'package:nova_relax_studio/experiences/exp_quiet_patterns.dart';
import 'package:nova_relax_studio/experiences/exp_ripple_touch.dart';
import 'package:nova_relax_studio/experiences/exp_slow_spin.dart';
import 'package:nova_relax_studio/experiences/exp_soft_bubbles.dart';
import 'package:nova_relax_studio/experiences/exp_star_drift.dart';
import 'package:nova_relax_studio/experiences/exp_zen_garden.dart';
import 'package:nova_relax_studio/features/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- Configuration -----------------------------------------------------------

String _param(String name, String fallback) {
  final defined = switch (name) {
    'CAPTURE_DIR' => const String.fromEnvironment('CAPTURE_DIR'),
    'CAPTURE_LANG' => const String.fromEnvironment('CAPTURE_LANG'),
    'CAPTURE_THEME' => const String.fromEnvironment('CAPTURE_THEME'),
    'CAPTURE_FONT_DIR' => const String.fromEnvironment('CAPTURE_FONT_DIR'),
    _ => '',
  };
  if (defined.isNotEmpty) return defined;
  final env = Platform.environment[name];
  return (env != null && env.isNotEmpty) ? env : fallback;
}

int _intParam(String name, int fallback) {
  final defined = switch (name) {
    'CAPTURE_WIDTH' => const int.fromEnvironment('CAPTURE_WIDTH'),
    'CAPTURE_HEIGHT' => const int.fromEnvironment('CAPTURE_HEIGHT'),
    'CAPTURE_RATIO' => const int.fromEnvironment('CAPTURE_RATIO'),
    _ => 0,
  };
  if (defined > 0) return defined;
  return int.tryParse(Platform.environment[name] ?? '') ?? fallback;
}

final String _outDir = _param('CAPTURE_DIR', 'build/captures');
final String _lang = _param('CAPTURE_LANG', 'fr');
final bool _dark = _param('CAPTURE_THEME', 'dark') != 'light';
final Size _logicalSize = Size(
  _intParam('CAPTURE_WIDTH', 390).toDouble(),
  _intParam('CAPTURE_HEIGHT', 844).toDouble(),
);
final double _ratio = _intParam('CAPTURE_RATIO', 2).toDouble();

// --- Polices réelles (anti-Ahem) ---------------------------------------------

/// Localise `bin/cache/artifacts/material_fonts` du SDK Flutter.
///
/// Cherche, dans l'ordre : CAPTURE_FONT_DIR, FLUTTER_ROOT, puis les
/// ancêtres de l'exécutable de test (flutter_tester vit dans le SDK).
Directory _materialFontsDir() {
  final candidates = <String>[];
  final override = _param('CAPTURE_FONT_DIR', '');
  if (override.isNotEmpty) candidates.add(override);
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
    if (File('$path/Roboto-Regular.ttf').existsSync() &&
        File('$path/MaterialIcons-Regular.otf').existsSync()) {
      return Directory(path);
    }
  }
  throw StateError(
    'Polices SDK introuvables (Roboto/MaterialIcons). '
    'Définir CAPTURE_FONT_DIR=<sdk>/bin/cache/artifacts/material_fonts. '
    'Sans elles, les captures montreraient les blocs Ahem : refusé.',
  );
}

Future<void> _loadRealFonts() async {
  final fonts = _materialFontsDir();
  Future<ByteData> bytes(String name) async {
    final file = File('${fonts.path}/$name');
    final data = await file.readAsBytes();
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
    roboto.addFont(bytes(name));
  }
  await roboto.load();

  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes('MaterialIcons-Regular.otf'));
  await icons.load();
}

/// Thème de l'app, avec la famille Roboto forcée partout.
///
/// Le thème ne déclare qu'un fontFamilyFallback : en test, tout style
/// sans famille explicite (textTheme, mais aussi les styles des thèmes
/// de composants — boutons, chips, champs...) retombe sur Ahem.
/// On patche donc chaque style concerné, uniquement pour la capture.
ThemeData _captureTheme() {
  final base = _dark ? NovaTheme.dark() : NovaTheme.light();

  TextStyle? roboto(TextStyle? style) => style?.copyWith(fontFamily: 'Roboto');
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
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle: roboto(base.appBarTheme.titleTextStyle),
      toolbarTextStyle: roboto(base.appBarTheme.toolbarTextStyle),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: robotoButton(base.filledButtonTheme.style),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: robotoButton(base.elevatedButtonTheme.style),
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
      labelStyle: roboto(base.inputDecorationTheme.labelStyle),
      helperStyle: roboto(base.inputDecorationTheme.helperStyle),
      errorStyle: roboto(base.inputDecorationTheme.errorStyle),
      floatingLabelStyle: roboto(base.inputDecorationTheme.floatingLabelStyle),
    ),
    listTileTheme: base.listTileTheme.copyWith(
      titleTextStyle: roboto(base.listTileTheme.titleTextStyle),
      subtitleTextStyle: roboto(base.listTileTheme.subtitleTextStyle),
      leadingAndTrailingTextStyle:
          roboto(base.listTileTheme.leadingAndTrailingTextStyle),
    ),
    tabBarTheme: base.tabBarTheme.copyWith(
      labelStyle: roboto(base.tabBarTheme.labelStyle),
      unselectedLabelStyle: roboto(base.tabBarTheme.unselectedLabelStyle),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      titleTextStyle: roboto(base.dialogTheme.titleTextStyle),
      contentTextStyle: roboto(base.dialogTheme.contentTextStyle),
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(
      textStyle: roboto(base.popupMenuTheme.textStyle),
      labelTextStyle: robotoState(base.popupMenuTheme.labelTextStyle),
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      contentTextStyle: roboto(base.snackBarTheme.contentTextStyle),
    ),
    tooltipTheme: base.tooltipTheme.copyWith(
      textStyle: roboto(base.tooltipTheme.textStyle),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      labelTextStyle: robotoState(base.navigationBarTheme.labelTextStyle),
    ),
  );
}

// --- Temps et gestes ----------------------------------------------------------

/// Avance le temps par petits pas : plusieurs expériences ignorent les
/// dt de ticker > 0,25 s, un seul gros pump les laisserait figées.
Future<void> _advance(WidgetTester tester, int milliseconds) async {
  var remaining = milliseconds;
  while (remaining > 0) {
    final step = math.min(remaining, 50);
    await tester.pump(Duration(milliseconds: step));
    remaining -= step;
  }
}

Offset _at(double fx, double fy) =>
    Offset(_logicalSize.width * fx, _logicalSize.height * fy);

Future<void> _tapAt(WidgetTester tester, double fx, double fy) async {
  await tester.tapAt(_at(fx, fy));
  await _advance(tester, 120);
}

/// Glissement suivant une suite de points (fractions de l'écran),
/// interpolé pour alimenter les reconnaisseurs pan en continu.
Future<void> _dragPath(
  WidgetTester tester,
  List<Offset> fractions, {
  int stepMs = 40,
}) async {
  final points = fractions.map((f) => _at(f.dx, f.dy)).toList();
  final gesture = await tester.startGesture(points.first);
  await _advance(tester, stepMs);
  for (var i = 1; i < points.length; i++) {
    const segments = 6;
    for (var s = 1; s <= segments; s++) {
      await gesture
          .moveTo(Offset.lerp(points[i - 1], points[i], s / segments)!);
      await _advance(tester, stepMs);
    }
  }
  await gesture.up();
  await _advance(tester, 120);
}

/// Arc de cercle autour du centre de la scène (orbit, slowSpin, jardin).
List<Offset> _arc({
  double cx = 0.5,
  double cy = 0.55,
  double rx = 0.32,
  double ry = 0.16,
  double from = 0,
  double to = math.pi * 1.2,
  int points = 8,
}) {
  return <Offset>[
    for (var i = 0; i < points; i++)
      Offset(
        cx + rx * math.cos(from + (to - from) * i / (points - 1)),
        cy + ry * math.sin(from + (to - from) * i / (points - 1)),
      ),
  ];
}

/// Interactions par expérience : amener chaque scène dans un état vivant
/// et photogénique, sans toucher aux contrôles (barre du haut, boutons
/// du bas). Les coordonnées sont des fractions de l'écran 390x844.
Future<void> _animate(WidgetTester tester, ExperienceId id) async {
  switch (id) {
    case ExperienceId.liquidFlow:
      await _advance(tester, 800);
      await _dragPath(tester, const <Offset>[
        Offset(0.15, 0.62),
        Offset(0.35, 0.45),
        Offset(0.55, 0.60),
        Offset(0.75, 0.42),
        Offset(0.88, 0.55),
      ]);
      await _advance(tester, 500);
    case ExperienceId.zenGarden:
      await _advance(tester, 700);
      await _tapAt(tester, 0.38, 0.50);
      await _tapAt(tester, 0.64, 0.62);
      await _dragPath(tester, _arc(cy: 0.56, rx: 0.30, ry: 0.13));
      await _advance(tester, 400);
    case ExperienceId.softBubbles:
      await _advance(tester, 2600);
      await _tapAt(tester, 0.35, 0.55);
      await _tapAt(tester, 0.65, 0.45);
      await _advance(tester, 500);
    case ExperienceId.lightCanvas:
      await _advance(tester, 700);
      await _dragPath(tester, _arc(cy: 0.52, rx: 0.30, ry: 0.15));
      await _dragPath(tester, const <Offset>[
        Offset(0.20, 0.68),
        Offset(0.45, 0.58),
        Offset(0.70, 0.68),
        Offset(0.85, 0.60),
      ]);
      await _advance(tester, 300);
    case ExperienceId.orbit:
      await _advance(tester, 1200);
      await _dragPath(tester, _arc(cy: 0.52, rx: 0.28, ry: 0.12));
      await _advance(tester, 800);
    case ExperienceId.pebbleStack:
      await _advance(tester, 700);
      for (var i = 0; i < 5; i++) {
        await _tapAt(tester, 0.5, 0.55);
        await _advance(tester, 200);
      }
      await _advance(tester, 500);
    case ExperienceId.breathingGlow:
      await _advance(tester, 700);
      await _tapAt(tester, 0.5, 0.52); // démarre le cycle
      await _advance(tester, 2600); // inspiration : la lueur a grandi
    case ExperienceId.starDrift:
      await _advance(tester, 900);
      await _tapAt(tester, 0.30, 0.45);
      await _tapAt(tester, 0.55, 0.60);
      await _tapAt(tester, 0.72, 0.40);
      await _tapAt(tester, 0.45, 0.72);
      await _advance(tester, 900);
    case ExperienceId.rippleTouch:
      await _advance(tester, 800);
      await _tapAt(tester, 0.38, 0.50);
      await _advance(tester, 350);
      await _tapAt(tester, 0.63, 0.62);
      await _advance(tester, 350);
      await _tapAt(tester, 0.52, 0.42);
      await _advance(tester, 450);
    case ExperienceId.colorMatch:
      await _advance(tester, 800);
      await _tapAt(tester, 0.22, 0.45);
      await _advance(tester, 450);
      await _tapAt(tester, 0.50, 0.45);
      await _advance(tester, 350);
    case ExperienceId.slowSpin:
      await _advance(tester, 800);
      await _dragPath(
        tester,
        _arc(cy: 0.53, rx: 0.30, ry: 0.14, to: math.pi * 1.6),
        stepMs: 25,
      );
      await _advance(tester, 700);
    case ExperienceId.quietPatterns:
      await _advance(tester, 800);
      await _tapAt(tester, 0.30, 0.64);
      await _tapAt(tester, 0.50, 0.74);
      await _tapAt(tester, 0.70, 0.64);
      await _tapAt(tester, 0.50, 0.56);
      await _advance(tester, 400);
  }
}

// --- Montage et capture --------------------------------------------------------

Future<NovaSettings> _settings({ExperienceId? favorite}) async {
  // Fichier hors test/ : l'analyzer ne voit pas le contexte de test.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final settings = await NovaSettings.load();
  settings
    ..dark = _dark
    ..language = _lang
    ..sound = false
    ..haptics = false
    ..reducedMotion = false
    ..favorites = <String>{
      ExperienceId.zenGarden.name,
      ExperienceId.breathingGlow.name,
      if (favorite != null) favorite.name,
    }
    ..sessions = 7
    ..totalSeconds = 7 * 180
    ..lastExperience = ExperienceId.breathingGlow.name;
  return settings;
}

Widget _experiencePage(
  ExperienceId id,
  NovaSettings settings,
  NovaSound sound,
) {
  return switch (id) {
    ExperienceId.liquidFlow =>
      LiquidFlowExperience(settings: settings, sound: sound),
    ExperienceId.zenGarden =>
      ZenGardenExperience(settings: settings, sound: sound),
    ExperienceId.softBubbles =>
      SoftBubblesExperience(settings: settings, sound: sound),
    ExperienceId.lightCanvas =>
      LightCanvasExperience(settings: settings, sound: sound),
    ExperienceId.orbit => OrbitExperience(settings: settings, sound: sound),
    ExperienceId.pebbleStack =>
      PebbleStackExperience(settings: settings, sound: sound),
    ExperienceId.breathingGlow =>
      BreathingGlowExperience(settings: settings, sound: sound),
    ExperienceId.starDrift =>
      StarDriftExperience(settings: settings, sound: sound),
    ExperienceId.rippleTouch =>
      RippleTouchExperience(settings: settings, sound: sound),
    ExperienceId.colorMatch =>
      ColorMatchExperience(settings: settings, sound: sound),
    ExperienceId.slowSpin =>
      SlowSpinExperience(settings: settings, sound: sound),
    ExperienceId.quietPatterns =>
      QuietPatternsExperience(settings: settings, sound: sound),
  };
}

String _snake(String camel) => camel.replaceAllMapped(
      RegExp('[A-Z]'),
      (m) => '_${m[0]!.toLowerCase()}',
    );

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  await tester.pump();
  // L'exception est vérifiée APRÈS l'écriture du PNG : une scène en
  // erreur doit quand même produire sa capture (preuve visuelle),
  // tout en faisant échouer le test pour signaler le bug.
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
  expect(bytes!.length, greaterThan(5000),
      reason: 'PNG suspectement petit pour $fileName (${bytes.length} o)');

  final dir = Directory(_outDir)..createSync(recursive: true);
  final file = File('${dir.path}/$fileName')..writeAsBytesSync(bytes);
  stdout.writeln('capture: ${file.path} '
      '(${(_logicalSize.width * _ratio).round()}x'
      '${(_logicalSize.height * _ratio).round()}, ${bytes.length} o)');
  expect(exception, isNull,
      reason: 'Exception/overflow pendant la capture de $fileName '
          '(PNG quand même écrit) : $exception');
}

Future<void> _pumpScreen(
  WidgetTester tester,
  GlobalKey boundaryKey,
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
        locale: Locale(_lang),
        builder: (context, child) => Directionality(
          textDirection: _lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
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
    stdout.writeln('captures -> $_outDir '
        '(lang=$_lang, theme=${_dark ? 'dark' : 'light'}, '
        '${_logicalSize.width.round()}x${_logicalSize.height.round()} '
        '@${_ratio}x)');
  });

  final suffix = '${_lang}_${_dark ? 'dark' : 'light'}';

  testWidgets('capture home', (tester) async {
    final settings = await _settings();
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);
    final boundaryKey = GlobalKey();

    await _pumpScreen(
      tester,
      boundaryKey,
      HomePage(settings: settings, sound: sound, onOpen: (_) {}),
    );
    await _advance(tester, 1600); // entrées en cascade terminées
    await _capture(tester, boundaryKey, '00_home_$suffix.png');
  });

  for (var i = 0; i < kExperiences.length; i++) {
    final info = kExperiences[i];
    final index = (i + 1).toString().padLeft(2, '0');
    testWidgets('capture ${info.id.name}', (tester) async {
      final settings = await _settings(favorite: info.id);
      final sound = NovaSound()..enabled = false;
      addTearDown(sound.dispose);
      final boundaryKey = GlobalKey();

      await _pumpScreen(
        tester,
        boundaryKey,
        _experiencePage(info.id, settings, sound),
      );
      await _animate(tester, info.id);
      await _capture(
        tester,
        boundaryKey,
        '${index}_${_snake(info.id.name)}_$suffix.png',
      );
    });
  }
}
