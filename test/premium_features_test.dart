import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/business/entitlement.dart';
import 'package:nova_relax_studio/business/premium_features.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/premium_themes.dart';
import 'package:nova_relax_studio/features/programs_page.dart';

void main() {
  group('Modèle 5 gratuites / 7 Premium (décision 15/12/2026)', () {
    test('exactement les 5 gratuites validées par Mustapha', () {
      expect(kFreeExperiences.toSet(), <ExperienceId>{
        ExperienceId.breathingGlow,
        ExperienceId.softBubbles,
        ExperienceId.colorMatch,
        ExperienceId.liquidFlow,
        ExperienceId.rippleTouch,
      });
      expect(kPremiumExperiences, hasLength(7));
      expect(
        <ExperienceId>{...kFreeExperiences, ...kPremiumExperiences},
        ExperienceId.values.toSet(),
      );
    });

    test('Free : 5 accessibles, 7 verrouillées', () {
      for (final id in kFreeExperiences) {
        expect(
          isExperienceAccessible(id, tier: NovaAccessTier.free),
          isTrue,
          reason: id.name,
        );
      }
      for (final id in kPremiumExperiences) {
        expect(
          isExperienceAccessible(id, tier: NovaAccessTier.free),
          isFalse,
          reason: id.name,
        );
      }
      expect(accessibleExperiences(NovaAccessTier.free), hasLength(5));
    });

    test('Premium et déblocage unique : les 12 accessibles', () {
      for (final tier in <NovaAccessTier>[
        NovaAccessTier.premium,
        NovaAccessTier.experiencesUnlock,
      ]) {
        for (final id in ExperienceId.values) {
          expect(
            isExperienceAccessible(id, tier: tier),
            isTrue,
            reason: '${tier.name} ${id.name}',
          );
        }
        expect(accessibleExperiences(tier), hasLength(12));
        expect(isAdsFree(tier), isTrue, reason: tier.name);
      }
      expect(isAdsFree(NovaAccessTier.free), isFalse);
    });

    test('thèmes/ambiances/programmes : Premium uniquement', () {
      expect(hasPremiumFeatures(NovaAccessTier.premium), isTrue);
      expect(hasPremiumFeatures(NovaAccessTier.experiencesUnlock), isFalse);
      expect(hasPremiumFeatures(NovaAccessTier.free), isFalse);
      for (final id in PremiumFeatureId.values) {
        expect(
          isPremiumFeatureUnlocked(id, tier: NovaAccessTier.premium),
          isTrue,
          reason: id.name,
        );
        expect(
          isPremiumFeatureUnlocked(id, tier: NovaAccessTier.free),
          isFalse,
          reason: id.name,
        );
      }
      // Le déblocage unique ouvre expériences + zéro pub, rien d'autre.
      expect(
        isPremiumFeatureUnlocked(
          PremiumFeatureId.premiumExperiences,
          tier: NovaAccessTier.experiencesUnlock,
        ),
        isTrue,
      );
      expect(
        isPremiumFeatureUnlocked(
          PremiumFeatureId.noAds,
          tier: NovaAccessTier.experiencesUnlock,
        ),
        isTrue,
      );
      expect(
        isPremiumFeatureUnlocked(
          PremiumFeatureId.premiumThemes,
          tier: NovaAccessTier.experiencesUnlock,
        ),
        isFalse,
      );
      expect(
        isPremiumFeatureUnlocked(
          PremiumFeatureId.guidedPrograms,
          tier: NovaAccessTier.experiencesUnlock,
        ),
        isFalse,
      );
    });
  });

  group('Aperçu rewarded : une séance, 1/jour, 2 h max', () {
    final now = DateTime(2026, 12, 15, 22);

    test('ouvre uniquement l\'expérience visée, pas les autres', () {
      final preview = ExperiencePreview.granted(
        experience: ExperienceId.zenGarden,
        now: now,
        grantOrdinal: 20000,
      );
      expect(
        isExperienceAccessible(
          ExperienceId.zenGarden,
          tier: NovaAccessTier.free,
          preview: preview,
          now: now,
        ),
        isTrue,
      );
      expect(
        isExperienceAccessible(
          ExperienceId.orbit,
          tier: NovaAccessTier.free,
          preview: preview,
          now: now,
        ),
        isFalse,
      );
      // L\'aperçu ne donne ni thèmes ni zéro-pub.
      expect(hasPremiumFeatures(NovaAccessTier.free), isFalse);
      expect(isAdsFree(NovaAccessTier.free), isFalse);
    });

    test('expire à exactement 2 h, actif à 1 h 59', () {
      final preview = ExperiencePreview.granted(
        experience: ExperienceId.orbit,
        now: now,
        grantOrdinal: 20000,
      );
      expect(preview.expiresAt, now.add(const Duration(hours: 2)));
      expect(
        preview.isActiveAt(now.add(const Duration(hours: 1, minutes: 59))),
        isTrue,
      );
      expect(preview.isActiveAt(now.add(const Duration(hours: 2))), isFalse);
      expect(
        isExperienceAccessible(
          ExperienceId.orbit,
          tier: NovaAccessTier.free,
          preview: preview,
          now: now.add(const Duration(hours: 2)),
        ),
        isFalse,
      );
    });

    test('quota : 1 par jour, même séance finie ou expirée', () {
      expect(
        canGrantPreviewToday(todayOrdinal: 20000, lastGrantOrdinal: null),
        isTrue,
      );
      expect(
        canGrantPreviewToday(todayOrdinal: 20000, lastGrantOrdinal: 20000),
        isFalse,
      );
      expect(
        canGrantPreviewToday(todayOrdinal: 20001, lastGrantOrdinal: 20000),
        isTrue,
      );
      expect(kPreviewDailyQuota, 1);
      expect(kPreviewDuration, const Duration(hours: 2));
    });
  });

  group('Entitlement : niveaux et déblocage préparé non vendu', () {
    ValidatedPurchase purchase(String productId) => ValidatedPurchase(
          productId: productId,
          verdict: const ValidationVerdict.valid(),
          source: ValidationSource.localProvisional,
          validatedAt: DateTime(2026, 12, 15),
        );
    final now = DateTime(2026, 12, 15, 22);

    test('aucun achat : Free, pubs présentes', () {
      final state = EntitlementState.derive(validated: const [], now: now);
      expect(state.tier, NovaAccessTier.free);
      expect(state.isPremium, isFalse);
      expect(state.isAdsFree, isFalse);
    });

    test('abonnement et lifetime : Premium, zéro pub', () {
      for (final id in <String>['nova_premium', 'nova_premium_lifetime']) {
        final state = EntitlementState.derive(
          validated: <ValidatedPurchase>[purchase(id)],
          now: now,
        );
        expect(state.tier, NovaAccessTier.premium, reason: id);
        expect(state.isAdsFree, isTrue, reason: id);
      }
    });

    test('déblocage non configuré : aucun produit ne le fonde', () {
      expect(ExperiencesUnlockConfig.productId, isNull);
      expect(ExperiencesUnlockConfig.isConfigured, isFalse);
      final state = EntitlementState.derive(
        validated: <ValidatedPurchase>[purchase('nova_experiences_unlock')],
        now: now,
      );
      expect(state.tier, NovaAccessTier.free);
    });

    test('déblocage configuré : 12 expériences + zéro pub, pas Premium', () {
      final state = EntitlementState.derive(
        validated: <ValidatedPurchase>[purchase('futur_produit_unlock')],
        unlockProductId: 'futur_produit_unlock',
        now: now,
      );
      expect(state.status, EntitlementStatus.experiencesUnlock);
      expect(state.tier, NovaAccessTier.experiencesUnlock);
      expect(state.isPremium, isFalse);
      expect(state.isAdsFree, isTrue);
      expect(hasPremiumFeatures(state.tier), isFalse);
    });

    test('Premium prime sur le déblocage', () {
      final state = EntitlementState.derive(
        validated: <ValidatedPurchase>[
          purchase('futur_produit_unlock'),
          purchase('nova_premium'),
        ],
        unlockProductId: 'futur_produit_unlock',
        now: now,
      );
      expect(state.tier, NovaAccessTier.premium);
    });
  });

  group('Catalogue premium', () {
    test('exactement les avantages réels du modèle 5/7', () {
      expect(kPremiumFeatures, hasLength(5));
      expect(
        kPremiumFeatures.map((f) => f.id).toSet(),
        PremiumFeatureId.values.toSet(),
      );
    });

    test('ids et clés l10n uniques, clés au format premium.*', () {
      final ids = kPremiumFeatures.map((f) => f.id).toSet();
      expect(ids, hasLength(kPremiumFeatures.length));
      final keys = <String>{
        for (final f in kPremiumFeatures) ...<String>[f.titleKey, f.descKey],
      };
      expect(keys, hasLength(kPremiumFeatures.length * 2));
      for (final key in keys) {
        expect(key, startsWith('premium.'));
      }
      // Chaque clé du catalogue est traduite dans les 3 langues.
      for (final code in <String>['en', 'fr', 'ar']) {
        for (final key in keys) {
          expect(S(code).t(key), isNot(key), reason: '$code $key');
        }
      }
    });

    test('premiumFeatureById retrouve chaque entrée', () {
      for (final feature in kPremiumFeatures) {
        expect(premiumFeatureById(feature.id), same(feature));
      }
    });
  });

  group('Thèmes premium', () {
    test('4 thèmes, un par id, clés l10n premium.theme.*', () {
      expect(kPremiumThemes, hasLength(4));
      expect(
        kPremiumThemes.map((t) => t.id).toSet(),
        PremiumThemeId.values.toSet(),
      );
      for (final theme in kPremiumThemes) {
        expect(theme.nameKey, 'premium.theme.${theme.id.name}.name');
        expect(theme.descKey, 'premium.theme.${theme.id.name}.desc');
        expect(theme.swatches, hasLength(3));
        expect(premiumThemeById(theme.id), same(theme));
      }
    });

    test('chaque thème construit un ThemeData clair et sombre réel', () {
      for (final palette in kPremiumThemes) {
        final dark = palette.themeData(Brightness.dark);
        final light = palette.themeData(Brightness.light);
        expect(dark.brightness, Brightness.dark, reason: palette.id.name);
        expect(light.brightness, Brightness.light, reason: palette.id.name);
        expect(dark.useMaterial3, isTrue);
        expect(dark.colorScheme, palette.darkScheme);
        expect(light.colorScheme, palette.lightScheme);
        expect(dark.scaffoldBackgroundColor, palette.scaffoldDark);
        expect(light.scaffoldBackgroundColor, palette.scaffoldLight);
        // Component themes really adopt the palette (not Nova defaults).
        expect(dark.cardTheme.color, palette.darkScheme.surfaceContainerLow);
        expect(
          dark.navigationBarTheme.backgroundColor,
          palette.darkScheme.surfaceContainer,
        );
        expect(
            light.appBarTheme.foregroundColor, palette.lightScheme.onSurface);
      }
    });

    test('fonds sombres plus sombres que fonds clairs, texte contrasté', () {
      for (final palette in kPremiumThemes) {
        expect(
          palette.scaffoldDark.computeLuminance(),
          lessThan(palette.scaffoldLight.computeLuminance()),
          reason: palette.id.name,
        );
        expect(
          palette.darkScheme.onSurface.computeLuminance(),
          greaterThan(palette.scaffoldDark.computeLuminance()),
          reason: palette.id.name,
        );
        expect(
          palette.lightScheme.onSurface.computeLuminance(),
          lessThan(palette.scaffoldLight.computeLuminance()),
          reason: palette.id.name,
        );
      }
    });

    test('primaires distinctes entre thèmes et différentes du gratuit', () {
      final primaries = kPremiumThemes.map((t) => t.darkScheme.primary).toSet();
      expect(primaries, hasLength(4));
      expect(primaries.contains(NovaColors.cyan), isFalse);
      // Gold signature kept as secondary in every dark palette.
      for (final palette in kPremiumThemes) {
        expect(palette.darkScheme.secondary, NovaColors.gold);
      }
    });

    test('premiumThemeIdFromName : round-trip et valeurs invalides', () {
      for (final id in PremiumThemeId.values) {
        expect(premiumThemeIdFromName(id.name), id);
      }
      expect(premiumThemeIdFromName(null), isNull);
      expect(premiumThemeIdFromName(''), isNull);
      expect(premiumThemeIdFromName('nova'), isNull);
    });

    test('premiumThemeData() est le raccourci documenté', () {
      final theme = premiumThemeData(PremiumThemeId.forest, Brightness.dark);
      expect(
        theme.scaffoldBackgroundColor,
        premiumThemeById(PremiumThemeId.forest).scaffoldDark,
      );
    });
  });

  group('Programmes guidés (données)', () {
    test('3 programmes : sommeil, respiration, focus', () {
      expect(kGuidedPrograms, hasLength(3));
      expect(
        kGuidedPrograms.map((p) => p.id).toSet(),
        GuidedProgramId.values.toSet(),
      );
      for (final program in kGuidedPrograms) {
        expect(guidedProgramById(program.id), same(program));
        expect(program.titleKey, 'program.${program.id.name}.title');
        expect(program.descKey, 'program.${program.id.name}.desc');
      }
    });

    test('étapes réelles : expériences existantes, durées positives', () {
      for (final program in kGuidedPrograms) {
        expect(program.steps, isNotEmpty, reason: program.id.name);
        var total = Duration.zero;
        for (var i = 0; i < program.steps.length; i++) {
          final step = program.steps[i];
          // Throws if the experience does not exist.
          expect(experienceById(step.experienceId).id, step.experienceId);
          expect(step.duration, greaterThan(Duration.zero));
          expect(
            step.guidanceKey,
            'program.${program.id.name}.step${i + 1}.guide',
          );
          total += step.duration;
        }
        expect(program.totalDuration, total);
        expect(program.firstExperience, program.steps.first.experienceId);
      }
    });

    test('durées totales annoncées : 12 / 11 / 11 minutes', () {
      expect(
        guidedProgramById(GuidedProgramId.sleep).totalDuration,
        const Duration(minutes: 12),
      );
      expect(
        guidedProgramById(GuidedProgramId.breathing).totalDuration,
        const Duration(minutes: 11),
      );
      expect(
        guidedProgramById(GuidedProgramId.focus).totalDuration,
        const Duration(minutes: 11),
      );
    });
  });

  group('ProgramsPage', () {
    Widget wrap({
      required bool isPremium,
      required ValueChanged<ExperienceId> onOpen,
      VoidCallback? onLocked,
    }) {
      // Tall viewport: real l10n copy made the cards taller than the
      // default 800x600 test surface, pushing buttons off-screen.
      TestWidgetsFlutterBinding.ensureInitialized()
          .platformDispatcher
          .views
          .first
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1.0;
      return MaterialApp(
        theme: NovaTheme.dark(),
        home: ProgramsPage(
          strings: const S('en'),
          isPremium: isPremium,
          onOpenExperience: onOpen,
          onLockedTap: onLocked,
          reducedMotion: true,
        ),
      );
    }

    testWidgets('verrouillée : aucun lancement, taps vers onLockedTap',
        (tester) async {
      final opened = <ExperienceId>[];
      var lockedTaps = 0;
      await tester.pumpWidget(
        wrap(
          isPremium: false,
          onOpen: opened.add,
          onLocked: () => lockedTaps++,
        ),
      );
      await tester.pumpAndSettle();

      // Banner unlock button.
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();
      expect(lockedTaps, 1);
      expect(opened, isEmpty);

      // First program start button (second FilledButton on screen).
      final startButton = find.byType(FilledButton).at(1);
      await tester.ensureVisible(startButton);
      await tester.pumpAndSettle();
      await tester.tap(startButton);
      await tester.pumpAndSettle();
      expect(lockedTaps, 2);
      expect(opened, isEmpty);
    });

    testWidgets('déverrouillée : start lance la 1re étape du programme',
        (tester) async {
      final opened = <ExperienceId>[];
      await tester.pumpWidget(
        wrap(isPremium: true, onOpen: opened.add, onLocked: () {}),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();
      expect(opened, <ExperienceId>[
        guidedProgramById(GuidedProgramId.sleep).firstExperience,
      ]);
    });

    testWidgets('déverrouillée : tap sur une étape ouvre son expérience',
        (tester) async {
      final opened = <ExperienceId>[];
      await tester.pumpWidget(
        wrap(isPremium: true, onOpen: opened.add, onLocked: () {}),
      );
      await tester.pumpAndSettle();

      // "Star Drift" is step 3 of the sleep program (proper name, stable
      // across languages and before/after l10n keys land).
      final step = find.text('Star Drift').first;
      await tester.ensureVisible(step);
      await tester.pumpAndSettle();
      await tester.tap(step);
      await tester.pumpAndSettle();
      expect(opened, <ExperienceId>[ExperienceId.starDrift]);
    });

    testWidgets('verrouillée sans onLockedTap : boutons désactivés',
        (tester) async {
      await tester.pumpWidget(
        wrap(isPremium: false, onOpen: (_) {}),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<FilledButton>(
        find.byType(FilledButton).first,
      );
      expect(button.onPressed, isNull);
    });
  });
}
