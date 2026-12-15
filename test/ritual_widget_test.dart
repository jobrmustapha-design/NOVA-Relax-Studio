import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/ritual.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:nova_relax_studio/core/sound.dart';
import 'package:nova_relax_studio/features/daily_pause.dart';
import 'package:nova_relax_studio/features/onboarding_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<NovaSettings> _settings(String language) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final settings = await NovaSettings.load();
  settings
    ..language = language
    ..sound = false
    ..haptics = false
    ..reducedMotion = true;
  return settings;
}

Widget _app(NovaSettings settings, Widget home) {
  return MaterialApp(
    theme: NovaTheme.dark(),
    locale: Locale(settings.language),
    builder: (context, child) => Directionality(
      textDirection:
          settings.strings.isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

/// Fait défiler la liste jusqu'à ce que [finder] soit construit et
/// visible (scrollUntilVisible échoue quand plusieurs Scrollable
/// coexistent, ex. les ChoiceChip de langue).
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 30; i++) {
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder.first);
      await tester.pump();
      return;
    }
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pump();
  }
  throw StateError('Élément introuvable après défilement: $finder');
}

void _useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Carte pause du jour', () {
    testWidgets('affiche pause, série et boutons (FR)', (tester) async {
      _useSize(tester, const Size(390, 844));
      final settings = await _settings('fr');
      await settings.completeOnboarding(goal: RitualGoal.stress);
      await tester.pumpWidget(
        _app(
          settings,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                DailyPauseCard(settings: settings, onStart: (_) {}),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Pause du jour'), findsOneWidget);
      expect(find.text('Autre pause'), findsOneWidget);
      expect(find.textContaining('série douce'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('état fait aujourd\u2019hui + refaire libre', (tester) async {
      _useSize(tester, const Size(390, 844));
      final settings = await _settings('fr');
      await settings.completeDailyPause(todayOrdinal());
      DailyPausePick? started;
      await tester.pumpWidget(
        _app(
          settings,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                DailyPauseCard(
                  settings: settings,
                  onStart: (pick) => started = pick,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Fait aujourd'), findsWidgets);
      await tester.tap(find.text('Refaire'));
      await tester.pump();
      expect(started, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('quota gratuit épuisé : bouton désactivé, note calme',
        (tester) async {
      _useSize(tester, const Size(390, 844));
      final settings = await _settings('fr');
      final ordinal = todayOrdinal();
      settings.dailyPickFor(ordinal);
      await settings.replaceDailyPause(ordinal, isPremiumEntitled: false);
      await tester.pumpWidget(
        _app(
          settings,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                DailyPauseCard(settings: settings, onStart: (_) {}),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Autre pause'),
      );
      expect(button.onPressed, isNull);
      expect(
        find.textContaining('Remplacement gratuit utilisé'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    for (final size in <Size>[
      const Size(320, 640),
      const Size(390, 844),
      const Size(800, 1280),
    ]) {
      testWidgets(
          'aucun débordement ${size.width}x${size.height} (FR + AR RTL)',
          (tester) async {
        _useSize(tester, size);
        for (final language in <String>['fr', 'ar']) {
          final settings = await _settings(language);
          await tester.pumpWidget(
            _app(
              settings,
              Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: <Widget>[
                    DailyPauseCard(settings: settings, onStart: (_) {}),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'débordement carte $language en $size',
          );
        }
      });
    }
  });

  group('Onboarding 90 s', () {
    testWidgets('parcours complet : objectif → moment → durée → prêt',
        (tester) async {
      _useSize(tester, const Size(390, 844));
      final settings = await _settings('fr');
      _captured.reset();
      await tester.pumpWidget(
        _app(
          settings,
          OnboardingPage(
            settings: settings,
            onDone: ({
              required goal,
              required moment,
              required durationMinutes,
              required startNow,
            }) {
              _captured
                ..goal = goal
                ..moment = moment
                ..duration = durationMinutes
                ..startNow = startNow;
            },
          ),
        ),
      );
      await tester.pump();
      // Premier écran : choix de langue visible, FR pré-sélectionné.
      expect(find.text('Votre langue'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Français'), findsOneWidget);
      expect(find.text('العربية'), findsOneWidget);
      await _scrollTo(tester, find.textContaining('pause quotidienne'));
      expect(find.textContaining('pause quotidienne'), findsWidgets);
      await _scrollTo(tester, find.text('Mieux dormir'));
      await tester.tap(find.text('Mieux dormir'));
      await tester.pump();
      await _scrollTo(tester, find.text('Continuer'));
      await tester.tap(find.text('Continuer'));
      await tester.pump();
      await _scrollTo(tester, find.text('Le soir'));
      await tester.tap(find.text('Le soir'));
      await tester.pump();
      await _scrollTo(tester, find.text('Continuer'));
      await tester.tap(find.text('Continuer'));
      await tester.pump();
      await _scrollTo(tester, find.text('5 minutes'));
      await tester.tap(find.text('5 minutes'));
      await tester.pump();
      await _scrollTo(tester, find.text('Continuer'));
      await tester.tap(find.text('Continuer'));
      await tester.pump();
      await _scrollTo(tester, find.text('Commencer ma première pause'));
      await tester.tap(find.text('Commencer ma première pause'));
      await tester.pump();
      expect(_captured.goal, RitualGoal.sleep);
      expect(_captured.moment, RitualMoment.evening);
      expect(_captured.duration, 5);
      expect(_captured.startNow, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('passable dès la première étape', (tester) async {
      _useSize(tester, const Size(390, 844));
      final settings = await _settings('en');
      _captured.reset();
      await tester.pumpWidget(
        _app(
          settings,
          OnboardingPage(
            settings: settings,
            onDone: ({
              required goal,
              required moment,
              required durationMinutes,
              required startNow,
            }) {
              _captured
                ..goal = goal
                ..moment = moment
                ..duration = durationMinutes
                ..startNow = startNow;
            },
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(_captured.startNow, isFalse);
      expect(tester.takeException(), isNull);
    });

    for (final size in <Size>[const Size(320, 640), const Size(800, 1280)]) {
      testWidgets('aucun débordement onboarding $size (AR RTL)',
          (tester) async {
        _useSize(tester, size);
        final settings = await _settings('ar');
        for (var step = 0; step < 4; step++) {
          await tester.pumpWidget(
            _app(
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
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'débordement onboarding AR étape $step en $size',
          );
        }
      });
    }
  });

  group('Session de pause', () {
    Future<NovaSettings> pumpSession(
      WidgetTester tester, {
      required Duration Function() clock,
      Duration sessionDuration = const Duration(minutes: 3),
    }) async {
      _useSize(tester, const Size(390, 844));
      final settings = await _settings('fr');
      final sound = NovaSound()..enabled = false;
      addTearDown(sound.dispose);
      final pick = settings.dailyPickFor(todayOrdinal());
      await tester.pumpWidget(
        _app(
          settings,
          PauseSessionPage(
            settings: settings,
            sound: sound,
            pick: pick,
            sessionDuration: sessionDuration,
            elapsedClock: clock,
            experiencePage: const Scaffold(
              body: Center(child: Text('Expérience')),
            ),
          ),
        ),
      );
      await tester.pump();
      return settings;
    }

    testWidgets('fin manuelle ≥ 60 % : pause faite, série +1', (tester) async {
      var elapsed = const Duration(seconds: 120);
      final settings = await pumpSession(tester, clock: () => elapsed);
      expect(find.textContaining('restantes'), findsOneWidget);
      await tester.tap(find.text('Terminer'));
      await tester.pump();
      expect(find.text('Pause du jour faite'), findsOneWidget);
      expect(settings.isPauseDone(todayOrdinal()), isTrue);
      expect(settings.streak.length, 1);
      elapsed = const Duration(seconds: 121);
      await tester.tap(find.text('Retour à l\u2019accueil'));
      await tester.pump();
      expect(settings.sessions, 1, reason: 'minutes comptées une fois');
      expect(tester.takeException(), isNull);
    });

    testWidgets('fin manuelle < 60 % : minutes comptées, pas faite',
        (tester) async {
      const elapsed = Duration(seconds: 30);
      final settings = await pumpSession(tester, clock: () => elapsed);
      await tester.tap(find.text('Terminer'));
      await tester.pump();
      expect(find.textContaining('Minutes comptées'), findsOneWidget);
      expect(settings.isPauseDone(todayOrdinal()), isFalse);
      expect(settings.streak.length, 0);
      await tester.tap(find.text('Retour à l\u2019accueil'));
      await tester.pump();
      expect(settings.sessions, 1);
      expect(settings.totalSeconds, 30);
      expect(tester.takeException(), isNull);
    });

    testWidgets('durée écoulée : fondu de fin, pause faite', (tester) async {
      var elapsed = const Duration(seconds: 10);
      final settings = await pumpSession(
        tester,
        clock: () => elapsed,
        sessionDuration: const Duration(seconds: 60),
      );
      elapsed = const Duration(seconds: 61);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pause du jour faite'), findsOneWidget);
      expect(settings.isPauseDone(todayOrdinal()), isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}

class _Captured {
  RitualGoal? goal;
  RitualMoment? moment;
  int? duration;
  bool? startNow;

  void reset() {
    goal = null;
    moment = null;
    duration = null;
    startNow = null;
  }
}

final _Captured _captured = _Captured();
