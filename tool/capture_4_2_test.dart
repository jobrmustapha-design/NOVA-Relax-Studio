/// Harness de captures corrections 4.2.0 (cadenas, paywall, états pub, langue),
/// onboarding) — même méthode que `tool/capture_screens_test.dart` :
/// vraies polices (Roboto + MaterialIcons du SDK, Noto Sans Arabic du
/// système pour l'AR RTL), téléphone 390x844 @2x, thème sombre.
///
///   flutter test tool/capture_4_2_test.dart \
///     --dart-define=CAPTURE_DIR=/chemin/sortie
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nova_relax_studio/business/ad_banner.dart';
import 'package:nova_relax_studio/business/paywall_page.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/ritual.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:nova_relax_studio/core/sound.dart';
import 'package:nova_relax_studio/features/home_page.dart';
import 'package:nova_relax_studio/features/onboarding_page.dart';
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
    ..favorites = <String>{ExperienceId.breathingGlow.name}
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

Future<GlobalKey> _pump(
  WidgetTester tester,
  NovaSettings settings,
  Widget home,
) async {
  tester.view.physicalSize = _logicalSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _captureTheme(),
        locale: Locale(settings.language),
        supportedLocales: const <Locale>[
          Locale('en'),
          Locale('fr'),
          Locale('ar'),
        ],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) => Directionality(
          textDirection:
              settings.strings.isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    ),
  );
  await _advance(tester, 700);
  return key;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadRealFonts();
  });

  testWidgets('captures 4.2.0', (tester) async {
    // 1. Onboarding FR : langue du téléphone + choix visible.
    var settings = await _settings('fr', onboardingDone: false);
    var key = await _pump(
      tester,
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
    await _capture(tester, key, '01_onboarding_langue_fr.png');

    // 2. Onboarding AR RTL.
    settings = await _settings('ar', onboardingDone: false);
    key = await _pump(
      tester,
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
    await _capture(tester, key, '02_onboarding_langue_ar_rtl.png');

    // 3. Accueil FR Free : pause du jour gratuite + bannière ancrée
    //    (vrai widget, état consentement honnête sans SDK résolu).
    settings = await _settings('fr');
    key = await _pump(
      tester,
      settings,
      HomePage(
        settings: settings,
        sound: NovaSound()..enabled = false,
        onOpen: (_) {},
        onLockedExperience: (_) {},
        onOpenPremium: () {},
        onOpenPrograms: () {},
        bottomBanner: const HomeAdBanner(isPremium: false),
      ),
    );
    await _capture(tester, key, '03_accueil_fr_free_banniere.png');

    // 4. Grille FR : cadenas Premium visibles.
    for (var i = 0; i < 24 && find.text('Zen Garden').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pump();
    }
    await _advance(tester, 400);
    await _capture(tester, key, '04_grille_cadenas_premium_fr.png');

    // 5. Paywall FR modèle 5/7.
    settings = await _settings('fr');
    key = await _pump(tester, settings, const PaywallPage());
    await _capture(tester, key, '05_paywall_fr_5_7.png');

    // 6. États honnêtes de la bannière (chargement/consentement/échec).
    settings = await _settings('fr');
    key = await _pump(
      tester,
      settings,
      Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: <Widget>[
              const Text(
                'États de la bannière accueil',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              const AdBannerPlaceholder(strings: S('fr')),
              const Divider(height: 32),
              AdBannerPlaceholder(
                strings: const S('fr'),
                consentNeeded: true,
                onConsent: () {},
              ),
              const Divider(height: 32),
              AdBannerPlaceholder(
                strings: const S('fr'),
                failed: true,
                onRetry: () {},
              ),
              const SizedBox(height: 16),
              const Text(
                'La vraie pub de test AdMob remplace ces états dès le '
                'chargement réussi (émulateur/Redmi, réseau + '
                'consentement résolu). Aucun état ne simule une pub.',
              ),
            ],
          ),
        ),
      ),
    );
    await _capture(tester, key, '06_banniere_etats_fr.png');

    // 7. Accueil AR RTL Free.
    settings = await _settings('ar');
    key = await _pump(
      tester,
      settings,
      HomePage(
        settings: settings,
        sound: NovaSound()..enabled = false,
        onOpen: (_) {},
        onLockedExperience: (_) {},
        onOpenPremium: () {},
        onOpenPrograms: () {},
        bottomBanner: const HomeAdBanner(isPremium: false),
      ),
    );
    await _capture(tester, key, '07_accueil_ar_rtl_free.png');
  });
}
