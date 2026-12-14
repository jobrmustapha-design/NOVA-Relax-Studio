import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/business/premium_features.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';
import 'package:nova_relax_studio/core/premium_themes.dart';
import 'package:nova_relax_studio/features/programs_page.dart';

void main() {
  group('TemporaryPremiumUnlock', () {
    late DateTime now;
    late TemporaryPremiumUnlock unlock;

    setUp(() {
      now = DateTime(2026, 12, 14, 10);
      unlock = TemporaryPremiumUnlock(clock: () => now);
    });

    test('inactif avant tout octroi', () {
      expect(unlock.isActive, isFalse);
      expect(unlock.expiresAt, isNull);
      expect(unlock.remaining, Duration.zero);
      expect(unlock.expiresAtEpochMs, isNull);
    });

    test('octroi rewarded : actif 24 h, expiration exacte retournée', () {
      final expiry = unlock.grantRewardedUnlock();
      expect(expiry, now.add(const Duration(hours: 24)));
      expect(unlock.expiresAt, expiry);
      expect(unlock.isActive, isTrue);
      expect(unlock.remaining, const Duration(hours: 24));
    });

    test('encore actif à 23 h 59, expiré à exactement 24 h', () {
      unlock.grantRewardedUnlock();
      now = now.add(const Duration(hours: 23, minutes: 59));
      expect(unlock.isActive, isTrue);
      expect(unlock.remaining, const Duration(minutes: 1));

      now = now.add(const Duration(minutes: 1));
      expect(unlock.isActive, isFalse);
      expect(unlock.remaining, Duration.zero);
    });

    test('un nouvel octroi pendant la fenêtre ne raccourcit jamais', () {
      final first = unlock.grantRewardedUnlock();
      now = now.add(const Duration(hours: 20));
      final second = unlock.grantRewardedUnlock();
      // now + 24 h is later than the first expiry: it extends.
      expect(second, now.add(const Duration(hours: 24)));
      expect(second.isAfter(first), isTrue);

      // Granting again immediately keeps the later expiry.
      final third = unlock.grantRewardedUnlock();
      expect(third, second);
    });

    test('octroi après expiration repart de maintenant', () {
      unlock.grantRewardedUnlock();
      now = now.add(const Duration(hours: 30));
      expect(unlock.isActive, isFalse);
      final expiry = unlock.grantRewardedUnlock();
      expect(expiry, now.add(const Duration(hours: 24)));
      expect(unlock.isActive, isTrue);
    });

    test('clear() désactive immédiatement', () {
      unlock.grantRewardedUnlock();
      unlock.clear();
      expect(unlock.isActive, isFalse);
      expect(unlock.expiresAt, isNull);
    });

    test('persistance : restore(expiresAtEpochMs) retrouve l’état', () {
      unlock.grantRewardedUnlock();
      final persisted = unlock.expiresAtEpochMs;
      expect(persisted, isNotNull);

      final restored = TemporaryPremiumUnlock(clock: () => now)
        ..restore(persisted);
      expect(restored.isActive, isTrue);
      expect(restored.expiresAt, unlock.expiresAt);

      now = now.add(const Duration(hours: 25));
      expect(restored.isActive, isFalse);
    });

    test('restore(null / 0 / négatif) efface, restore(passé) est inactif', () {
      unlock.grantRewardedUnlock();
      unlock.restore(null);
      expect(unlock.isActive, isFalse);
      expect(unlock.expiresAt, isNull);

      unlock.restore(0);
      expect(unlock.expiresAt, isNull);
      unlock.restore(-42);
      expect(unlock.expiresAt, isNull);

      final past = now.subtract(const Duration(hours: 1));
      unlock.restore(past.millisecondsSinceEpoch);
      expect(unlock.isActive, isFalse);
      expect(unlock.remaining, Duration.zero);
    });

    test('durée personnalisable', () {
      final short = TemporaryPremiumUnlock(
        clock: () => now,
        duration: const Duration(hours: 2),
      );
      final expiry = short.grantRewardedUnlock();
      expect(expiry, now.add(const Duration(hours: 2)));
      now = now.add(const Duration(hours: 2));
      expect(short.isActive, isFalse);
    });

    test('fonctions pures : expiry et borne exclusive', () {
      final granted = DateTime(2026, 1, 1, 8);
      final expiry = temporaryUnlockExpiry(granted);
      expect(expiry, granted.add(kTemporaryUnlockDuration));
      expect(kTemporaryUnlockDuration, const Duration(hours: 24));
      expect(isTemporaryUnlockActiveAt(null, granted), isFalse);
      expect(
        isTemporaryUnlockActiveAt(
            expiry,
            expiry.subtract(
              const Duration(seconds: 1),
            )),
        isTrue,
      );
      expect(isTemporaryUnlockActiveAt(expiry, expiry), isFalse);
    });
  });

  group('PremiumAccess', () {
    test('achat seul, unlock seul, les deux, aucun', () {
      expect(
        const PremiumAccess(isPremium: true, temporaryUnlockActive: false)
            .hasPremiumAccess,
        isTrue,
      );
      expect(
        const PremiumAccess(isPremium: false, temporaryUnlockActive: true)
            .hasPremiumAccess,
        isTrue,
      );
      expect(
        const PremiumAccess(isPremium: true, temporaryUnlockActive: true)
            .hasPremiumAccess,
        isTrue,
      );
      expect(
        const PremiumAccess(isPremium: false, temporaryUnlockActive: false)
            .hasPremiumAccess,
        isFalse,
      );
    });

    test('from() lit l’état vivant du déblocage temporaire', () {
      var now = DateTime(2026, 12, 14, 10);
      final unlock = TemporaryPremiumUnlock(clock: () => now);
      expect(
        PremiumAccess.from(isPremium: false, unlock: unlock).hasPremiumAccess,
        isFalse,
      );
      unlock.grantRewardedUnlock();
      expect(
        PremiumAccess.from(isPremium: false, unlock: unlock).hasPremiumAccess,
        isTrue,
      );
      now = now.add(const Duration(hours: 24));
      expect(
        PremiumAccess.from(isPremium: false, unlock: unlock).hasPremiumAccess,
        isFalse,
      );
    });
  });

  group('Catalogue premium', () {
    test('exactement les avantages réels : thèmes + programmes', () {
      expect(kPremiumFeatures, hasLength(2));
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
    });

    test('premiumFeatureById retrouve chaque entrée', () {
      for (final feature in kPremiumFeatures) {
        expect(premiumFeatureById(feature.id), same(feature));
      }
    });

    test('fonctionnalités verrouillées sans accès, ouvertes avec', () {
      for (final id in PremiumFeatureId.values) {
        expect(
          isPremiumFeatureUnlocked(id, hasPremiumAccess: false),
          isFalse,
        );
        expect(isPremiumFeatureUnlocked(id, hasPremiumAccess: true), isTrue);
      }
    });
  });

  group('Garde Free : les 12 expériences toujours accessibles', () {
    test('kFreeExperiences couvre les 12 expériences', () {
      expect(kFreeExperiences, hasLength(12));
      expect(kFreeExperiences.toSet(), ExperienceId.values.toSet());
    });

    test('chaque expérience est accessible sans premium', () {
      for (final id in ExperienceId.values) {
        expect(isExperienceFree(id), isTrue, reason: id.name);
        expect(
          isExperienceAccessible(id, hasPremiumAccess: false),
          isTrue,
          reason: id.name,
        );
        expect(
          isExperienceAccessible(id, hasPremiumAccess: true),
          isTrue,
          reason: id.name,
        );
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
