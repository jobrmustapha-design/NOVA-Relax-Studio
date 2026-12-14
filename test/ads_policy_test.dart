// Tests unitaires de la politique publicitaire NOVA (fonctions pures).
//
// Aucun plugin requis : `ads_config.dart` est du Dart pur, ces tests
// tournent même avant l'ajout de google_mobile_ads au pubspec.
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/business/ads_config.dart';

void main() {
  group('AdsConfig — identifiants', () {
    test('mode test : identifiants de test officiels Google uniquement', () {
      const config = AdsConfig();
      expect(config.useTestAds, isTrue);
      expect(config.androidAppId, 'ca-app-pub-3940256099942544~3347511713');
      expect(config.bannerUnitId, 'ca-app-pub-3940256099942544/6300978111');
      expect(
        config.rewardedUnitId,
        'ca-app-pub-3940256099942544/5224354917',
      );
      expect(config.isReady, isTrue);
    });

    test('production sans IDs fournis : fail-safe, aucune pub', () {
      const config = AdsConfig(useTestAds: false);
      expect(config.androidAppId, isNull);
      expect(config.bannerUnitId, isNull);
      expect(config.rewardedUnitId, isNull);
      expect(config.isReady, isFalse);
    });

    test('production avec IDs fournis : ils sont utilisés tels quels', () {
      const config = AdsConfig(
        useTestAds: false,
        productionAndroidAppId: 'ca-app-pub-0000000000000000~0000000000',
        productionBannerUnitId: 'ca-app-pub-0000000000000000/0000000001',
        productionRewardedUnitId: 'ca-app-pub-0000000000000000/0000000002',
      );
      expect(config.isReady, isTrue);
      expect(config.bannerUnitId, 'ca-app-pub-0000000000000000/0000000001');
      expect(config.rewardedUnitId, 'ca-app-pub-0000000000000000/0000000002');
    });
  });

  group('AdPolicy.canRequestAds — consentement UMP', () {
    test('statut inconnu ou requis : aucune demande', () {
      expect(AdPolicy.canRequestAds(AdsConsentStatus.unknown), isFalse);
      expect(AdPolicy.canRequestAds(AdsConsentStatus.required), isFalse);
    });

    test('consentement obtenu ou non requis : demandes autorisées', () {
      expect(AdPolicy.canRequestAds(AdsConsentStatus.obtained), isTrue);
      expect(AdPolicy.canRequestAds(AdsConsentStatus.notRequired), isTrue);
    });

    test('refus : demandes autorisées en non-personnalisé uniquement', () {
      expect(AdPolicy.canRequestAds(AdsConsentStatus.refused), isTrue);
      expect(
        AdPolicy.requiresNonPersonalizedAds(AdsConsentStatus.refused),
        isTrue,
      );
      expect(
        AdPolicy.personalizedAdsAllowed(AdsConsentStatus.refused),
        isFalse,
      );
    });

    test('personnalisation permise seulement si obtenu / non requis', () {
      expect(
        AdPolicy.personalizedAdsAllowed(AdsConsentStatus.obtained),
        isTrue,
      );
      expect(
        AdPolicy.personalizedAdsAllowed(AdsConsentStatus.notRequired),
        isTrue,
      );
      expect(
        AdPolicy.personalizedAdsAllowed(AdsConsentStatus.unknown),
        isFalse,
      );
      expect(
        AdPolicy.personalizedAdsAllowed(AdsConsentStatus.required),
        isFalse,
      );
      expect(
        AdPolicy.requiresNonPersonalizedAds(AdsConsentStatus.obtained),
        isFalse,
      );
    });
  });

  group('AdPolicy.canShowBanner', () {
    bool banner({
      bool isPremium = false,
      bool isInSession = false,
      AdsConsentStatus consentStatus = AdsConsentStatus.obtained,
      bool isLaunch = false,
      bool isHomeScreen = true,
    }) =>
        AdPolicy.canShowBanner(
          isPremium: isPremium,
          isInSession: isInSession,
          consentStatus: consentStatus,
          isLaunch: isLaunch,
          isHomeScreen: isHomeScreen,
        );

    test('cas nominal : accueil, gratuit, consentement obtenu', () {
      expect(banner(), isTrue);
      expect(banner(consentStatus: AdsConsentStatus.notRequired), isTrue);
      // Refus : bannière non personnalisée autorisée.
      expect(banner(consentStatus: AdsConsentStatus.refused), isTrue);
    });

    test('Premium = zéro pub', () {
      expect(banner(isPremium: true), isFalse);
    });

    test('jamais pendant une session', () {
      expect(banner(isInSession: true), isFalse);
    });

    test('jamais au lancement', () {
      expect(banner(isLaunch: true), isFalse);
    });

    test('accueil uniquement', () {
      expect(banner(isHomeScreen: false), isFalse);
    });

    test('consentement non résolu : pas de bannière', () {
      expect(banner(consentStatus: AdsConsentStatus.unknown), isFalse);
      expect(banner(consentStatus: AdsConsentStatus.required), isFalse);
    });
  });

  group('AdPolicy.canShowRewarded', () {
    bool rewarded({
      bool isPremium = false,
      bool isInSession = false,
      AdsConsentStatus consentStatus = AdsConsentStatus.obtained,
      bool userInitiated = true,
    }) =>
        AdPolicy.canShowRewarded(
          isPremium: isPremium,
          isInSession: isInSession,
          consentStatus: consentStatus,
          userInitiated: userInitiated,
        );

    test('cas nominal : tap explicite, hors session, gratuit', () {
      expect(rewarded(), isTrue);
      expect(rewarded(consentStatus: AdsConsentStatus.refused), isTrue);
    });

    test('jamais forcé : sans initiative utilisateur, refusé', () {
      expect(rewarded(userInitiated: false), isFalse);
    });

    test('Premium = zéro pub, rewarded compris', () {
      expect(rewarded(isPremium: true), isFalse);
    });

    test('jamais pendant une session', () {
      expect(rewarded(isInSession: true), isFalse);
    });

    test('consentement non résolu : pas de rewarded', () {
      expect(rewarded(consentStatus: AdsConsentStatus.unknown), isFalse);
      expect(rewarded(consentStatus: AdsConsentStatus.required), isFalse);
    });
  });

  group('ThemeUnlockReward — déblocage 24 h', () {
    test('durée de déblocage : exactement 24 heures', () {
      expect(ThemeUnlockReward.unlockDuration, const Duration(hours: 24));
      final earned = DateTime.utc(2026, 12, 14, 10);
      final reward = ThemeUnlockReward.earnedAt(earned);
      expect(reward.unlockedUntil, DateTime.utc(2026, 12, 15, 10));
    });

    test('actif avant l\'échéance, inactif à partir de l\'échéance', () {
      final reward = ThemeUnlockReward.earnedAt(DateTime.utc(2026, 12, 14, 10));
      expect(reward.isActiveAt(DateTime.utc(2026, 12, 14, 10)), isTrue);
      expect(
        reward.isActiveAt(DateTime.utc(2026, 12, 15, 9, 59, 59)),
        isTrue,
      );
      expect(reward.isActiveAt(DateTime.utc(2026, 12, 15, 10)), isFalse);
      expect(reward.isActiveAt(DateTime.utc(2026, 12, 16)), isFalse);
    });
  });
}
