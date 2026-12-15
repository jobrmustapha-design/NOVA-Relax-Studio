// Tests des corrections 4.2.0 (retours Redmi Mustapha 15/12/2026) :
// gating 5 gratuites / 7 Premium, pause du jour Free sans mur,
// aperçu rewarded 1/jour, langue automatique + choix initial,
// cadenas visibles, états honnêtes de la bannière, parité l10n.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/business/ad_banner.dart';
import 'package:nova_relax_studio/business/paywall_page.dart';
import 'package:nova_relax_studio/business/premium_features.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/ritual.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:nova_relax_studio/core/sound.dart';
import 'package:nova_relax_studio/features/home_page.dart';
import 'package:nova_relax_studio/features/onboarding_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<NovaSettings> _load(Map<String, Object> values, {String? device}) async {
  SharedPreferences.setMockInitialValues(values);
  return NovaSettings.load(deviceLanguageCode: device);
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Langue automatique au premier lancement', () {
    test('fr → FR, ar → AR, en et autres → EN', () {
      expect(resolveInitialLanguage('fr'), 'fr');
      expect(resolveInitialLanguage('fr-FR'), 'fr');
      expect(resolveInitialLanguage('ar'), 'ar');
      expect(resolveInitialLanguage('ar_EG'), 'ar');
      expect(resolveInitialLanguage('en'), 'en');
      expect(resolveInitialLanguage('de'), 'en');
      expect(resolveInitialLanguage('es'), 'en');
      expect(resolveInitialLanguage(null), 'en');
      expect(resolveInitialLanguage(''), 'en');
    });

    test('premier lancement : langue du téléphone', () async {
      expect((await _load(const {}, device: 'fr')).language, 'fr');
      final ar = await _load(const {}, device: 'ar');
      expect(ar.language, 'ar');
      expect(ar.strings.isRtl, isTrue);
      expect((await _load(const {}, device: 'de')).language, 'en');
    });

    test('choix persisté prime sur la langue du téléphone', () async {
      final settings = await _load(
        const <String, Object>{'nova3.language': 'en'},
        device: 'fr',
      );
      expect(settings.language, 'en');
    });

    test('choix onboarding persisté après rechargement', () async {
      final settings = await _load(const {}, device: 'fr');
      await settings.setLanguage('ar');
      final reloaded = await NovaSettings.load(deviceLanguageCode: 'fr');
      expect(reloaded.language, 'ar');
      expect(reloaded.strings.isRtl, isTrue);
    });

    test('onboarding terminé sans toucher la langue : choix persisté',
        () async {
      final settings = await _load(const {}, device: 'fr');
      await settings.completeOnboarding();
      final reloaded = await NovaSettings.load(deviceLanguageCode: 'de');
      expect(reloaded.language, 'fr');
    });
  });

  group('Pause du jour Free : jamais un mur', () {
    test('tirage Free uniquement parmi les 5 gratuites, tous objectifs', () {
      for (final goal in RitualGoal.values) {
        for (final moment in RitualMoment.values) {
          for (var ordinal = 20000; ordinal < 20060; ordinal++) {
            final pick = chooseDailyPause(
              ordinal: ordinal,
              goal: goal,
              moment: moment,
              allowedExperiences: kFreeExperiences.toSet(),
            );
            expect(
              kFreeExperiences.contains(pick.experience),
              isTrue,
              reason: '${goal.name} ${moment.name} $ordinal '
                  '${pick.experience.name}',
            );
          }
        }
      }
    });

    test('remplacement Free reste dans les gratuites', () async {
      final settings = await _load(const {});
      const ordinal = 20000;
      final first = settings.dailyPickFor(
        ordinal,
        allowedExperiences: kFreeExperiences.toSet(),
      );
      expect(kFreeExperiences.contains(first.experience), isTrue);
      final replaced = await settings.replaceDailyPause(
        ordinal,
        isPremiumEntitled: false,
        allowedExperiences: kFreeExperiences.toSet(),
      );
      expect(replaced, isTrue);
      expect(
        kFreeExperiences.contains(settings.dailyPick!.experience),
        isTrue,
      );
    });

    test('tirage persisté Premium devenu inaccessible : retiré gratuit',
        () async {
      final settings = await _load(const <String, Object>{
        'nova5.pickOrdinal': 20000,
        'nova5.pickExperience': 'zenGarden',
        'nova5.pickAmbience': 'rain',
      });
      final pick = settings.dailyPickFor(
        20000,
        allowedExperiences: kFreeExperiences.toSet(),
      );
      expect(kFreeExperiences.contains(pick.experience), isTrue);
      // Le remplacement gratuit n'a pas été consommé par le retrait.
      expect(settings.replacementsUsed, 0);
    });

    test('Premium : tirage sur tout le catalogue possible', () {
      final seen = <ExperienceId>{};
      for (var ordinal = 20000; ordinal < 20120; ordinal++) {
        seen.add(
          chooseDailyPause(
            ordinal: ordinal,
            goal: RitualGoal.pause,
            moment: RitualMoment.daytime,
          ).experience,
        );
      }
      expect(seen.intersection(kPremiumExperiences.toSet()), isNotEmpty);
    });
  });

  group('Aperçu rewarded persisté : quota et fin de séance', () {
    test('octroi, rechargement, fin de séance, quota conservé', () async {
      final settings = await _load(const {});
      final now = DateTime(2026, 12, 15, 22);
      await settings.grantPreview(
        ExperiencePreview.granted(
          experience: ExperienceId.orbit,
          now: now,
          grantOrdinal: 20000,
        ),
      );
      expect(settings.activePreview(now)?.experience, ExperienceId.orbit);
      expect(
        settings.activePreview(now.add(const Duration(hours: 2))),
        isNull,
      );

      final reloaded = await NovaSettings.load();
      expect(reloaded.preview?.experience, ExperienceId.orbit);
      expect(reloaded.previewGrantOrdinal, 20000);
      expect(
        canGrantPreviewToday(
          todayOrdinal: 20000,
          lastGrantOrdinal: reloaded.previewGrantOrdinal,
        ),
        isFalse,
      );

      await reloaded.endPreview();
      expect(reloaded.preview, isNull);
      expect(reloaded.previewGrantOrdinal, 20000);
      final again = await NovaSettings.load();
      expect(again.preview, isNull);
      expect(again.previewGrantOrdinal, 20000);
    });

    test('ancien déblocage 24 h jamais relu comme aperçu', () async {
      final settings = await _load(<String, Object>{
        'nova4.premiumUnlockExpiryMs': DateTime(2027).millisecondsSinceEpoch,
      });
      expect(settings.preview, isNull);
      expect(settings.previewGrantOrdinal, isNull);
    });
  });

  group('Parité l10n EN/FR/AR', () {
    test('mêmes clés exactement dans les trois langues', () {
      final byLanguage = l10nKeysByLanguage;
      expect(byLanguage.keys.toSet(), <String>{'en', 'fr', 'ar'});
      expect(byLanguage['fr'], byLanguage['en']);
      expect(byLanguage['ar'], byLanguage['en']);
    });

    test('aucune valeur vide, aucun fallback sur la clé', () {
      for (final code in <String>['en', 'fr', 'ar']) {
        final s = S(code);
        for (final key in l10nKeysByLanguage[code]!) {
          final value = s.t(key);
          expect(value.trim(), isNotEmpty, reason: '$code $key');
          // 'minutes'/'moments' : le mot est identique à la clé.
          if (key != 'minutes' && key != 'moments') {
            expect(value, isNot(key), reason: '$code $key non traduite');
          }
        }
      }
    });

    test('textes du modèle 5/7 présents et sans promesse 24 h', () {
      for (final code in <String>['en', 'fr', 'ar']) {
        final s = S(code);
        expect(s.t('premium.badge').trim(), isNotEmpty);
        expect(s.t('premium.rewarded.desc'), isNot(contains('24')));
        expect(s.t('homeSubtitle'), isNot(contains('24')));
      }
    });
  });

  group('Accueil : cadenas Premium visibles et clics honnêtes', () {
    Future<NovaSettings> homeSettings(String language) async {
      final settings = await _load(const {});
      settings
        ..language = language
        ..sound = false
        ..haptics = false
        ..reducedMotion = true
        ..onboardingDone = true;
      return settings;
    }

    testWidgets('Free FR : cadenas, clic verrouillé ≠ ouverture',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final settings = await homeSettings('fr');
      ExperienceInfo? opened;
      ExperienceInfo? locked;
      await tester.pumpWidget(
        _app(
          settings,
          HomePage(
            settings: settings,
            sound: NovaSound()..enabled = false,
            onOpen: (info) => opened = info,
            onLockedExperience: (info) => locked = info,
          ),
        ),
      );
      await tester.pump();
      // Descendre jusqu'à la grille.
      for (var i = 0;
          i < 20 && find.text('Zen Garden').evaluate().isEmpty;
          i++) {
        await tester.drag(
          find.byType(ListView).first,
          const Offset(0, -400),
        );
        await tester.pump();
      }
      expect(find.text('Zen Garden'), findsWidgets);
      expect(find.text('Premium'), findsWidgets);
      expect(find.byIcon(Icons.lock_rounded), findsWidgets);
      await tester.ensureVisible(find.text('Zen Garden').first);
      await tester.pump();
      await tester.tap(find.text('Zen Garden').first);
      await tester.pump();
      expect(locked?.id, ExperienceId.zenGarden);
      expect(opened, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Premium : aucun cadenas', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final settings = await homeSettings('en');
      await tester.pumpWidget(
        _app(
          settings,
          HomePage(
            settings: settings,
            sound: NovaSound()..enabled = false,
            onOpen: (_) {},
            tier: NovaAccessTier.premium,
            isPremium: true,
            isPremiumEntitled: true,
          ),
        ),
      );
      await tester.pump();
      for (var i = 0;
          i < 20 && find.text('Zen Garden').evaluate().isEmpty;
          i++) {
        await tester.drag(
          find.byType(ListView).first,
          const Offset(0, -400),
        );
        await tester.pump();
      }
      expect(find.text('Zen Garden'), findsWidgets);
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
    });
  });

  group('Bannière : états honnêtes', () {
    testWidgets('chargement, consentement, échec + réessai (FR)',
        (tester) async {
      var retries = 0;
      var consents = 0;
      Widget wrap(AdBannerPlaceholder child) => MaterialApp(
            theme: NovaTheme.dark(),
            home: Scaffold(body: child),
          );
      await tester.pumpWidget(
        wrap(const AdBannerPlaceholder(strings: S('fr'))),
      );
      expect(find.textContaining('Chargement'), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          AdBannerPlaceholder(
            strings: const S('fr'),
            consentNeeded: true,
            onConsent: () => consents++,
          ),
        ),
      );
      expect(find.textContaining('consentement'), findsOneWidget);
      await tester.tap(find.text('Choisir'));
      expect(consents, 1);

      await tester.pumpWidget(
        wrap(
          AdBannerPlaceholder(
            strings: const S('fr'),
            failed: true,
            onRetry: () => retries++,
          ),
        ),
      );
      expect(find.textContaining('indisponible'), findsOneWidget);
      await tester.tap(find.text('Réessayer'));
      expect(retries, 1);
    });
  });

  group('Paywall honnête modèle 5/7', () {
    testWidgets('FR : 5 gratuites, 7 Premium, pause du jour gratuite',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: <Locale>[Locale('en'), Locale('fr'), Locale('ar')],
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: PaywallPage(),
        ),
      );
      await tester.pump();
      expect(find.text('Cinq expériences gratuites'), findsOneWidget);
      expect(find.text('Sept expériences Premium'), findsOneWidget);
      expect(find.text('Pause du jour et série douce'), findsOneWidget);
      expect(find.textContaining('douze expériences'), findsNothing);
    });
  });

  group('Onboarding : choix de langue premier écran', () {
    testWidgets('AR pré-sélectionné RTL, tap FR retraduit et persiste',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final settings = await _load(const {}, device: 'ar');
      settings.reducedMotion = true;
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
            }) {},
          ),
        ),
      );
      await tester.pump();
      expect(find.text('لغتك'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('لغتك'))),
        TextDirection.rtl,
      );
      await tester.tap(find.text('Français'));
      await tester.pump();
      expect(settings.language, 'fr');
      final reloaded = await NovaSettings.load(deviceLanguageCode: 'ar');
      expect(reloaded.language, 'fr');
    });
  });
}
