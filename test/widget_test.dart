import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:nova_relax_studio/core/sound.dart';
import 'package:nova_relax_studio/features/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Prépare des réglages mockés, sans son ni animation décorative,
/// pour un rendu déterministe.
Future<NovaSettings> _mockSettings({String language = 'en'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final settings = await NovaSettings.load();
  await settings.setLanguage(language);
  await settings.setReducedMotion(true);
  await settings.setSound(false);
  return settings;
}

/// Surface haute : toute la page d'accueil (grille des 12 cartes incluse)
/// est construite, même si elle utilise une liste paresseuse.
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 8000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Pump borné : jamais pumpAndSettle, les animations décoratives
/// continues de l'accueil ne doivent pas bloquer le test.
Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HomePage affiche NOVA et au moins une expérience (EN, sombre)',
      (tester) async {
    _useTallSurface(tester);
    final settings = await _mockSettings();
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: NovaTheme.dark(),
        home: HomePage(
          settings: settings,
          sound: sound,
          onOpen: (_) {},
        ),
      ),
    );
    await _pumpFrames(tester);

    expect(find.textContaining('NOVA'), findsWidgets,
        reason: 'L\'en-tête NOVA doit être visible sur l\'accueil');

    final visibleNames = ExperienceId.values
        .map(settings.strings.expName)
        .where((name) => find.text(name).evaluate().isNotEmpty)
        .toList(growable: false);
    expect(visibleNames, isNotEmpty,
        reason: 'Au moins un nom d\'expérience doit être affiché');

    expect(tester.takeException(), isNull);
  });

  testWidgets('taper une expérience appelle onOpen avec son info',
      (tester) async {
    _useTallSurface(tester);
    final settings = await _mockSettings();
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);

    ExperienceInfo? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: NovaTheme.dark(),
        home: HomePage(
          settings: settings,
          sound: sound,
          onOpen: (info) => opened = info,
        ),
      ),
    );
    await _pumpFrames(tester);

    // Première expérience dont le nom est effectivement rendu.
    Finder? target;
    for (final id in ExperienceId.values) {
      final finder = find.text(settings.strings.expName(id));
      if (finder.evaluate().isNotEmpty) {
        target = finder.first;
        break;
      }
    }
    expect(target, isNotNull,
        reason: 'Aucun nom d\'expérience rendu, impossible de taper');

    await tester.tap(target!, warnIfMissed: false);
    await _pumpFrames(tester);

    expect(opened, isNotNull,
        reason: 'Le tap sur une carte doit déclencher onOpen');
    expect(kExperiences, contains(opened));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomePage se rend en arabe RTL et thème clair sans erreur',
      (tester) async {
    _useTallSurface(tester);
    final settings = await _mockSettings(language: 'ar');
    final sound = NovaSound()..enabled = false;
    addTearDown(sound.dispose);

    expect(settings.strings.isRtl, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: NovaTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: HomePage(
            settings: settings,
            sound: sound,
            onOpen: (_) {},
          ),
        ),
      ),
    );
    await _pumpFrames(tester);

    expect(find.textContaining('NOVA'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
