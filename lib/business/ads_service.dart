/// Service AdMob + UMP (User Messaging Platform) de NOVA Relax Studio.
///
/// Responsabilités :
///  1. recueillir le consentement UMP AVANT toute demande publicitaire ;
///  2. initialiser le SDK Google Mobile Ads une fois le consentement résolu ;
///  3. exposer l'état de consentement à l'UI (bannière, offre rewarded) ;
///  4. charger et afficher la vidéo récompensée facultative, dont la
///     récompense réelle est un déblocage de thème premium de 24 h.
///
/// Aucune publicité n'est demandée si la configuration n'est pas prête
/// (identifiants de production absents et mode test désactivé), si le
/// consentement l'interdit, ou pour un utilisateur Premium — voir
/// [AdPolicy] dans `ads_config.dart`, appliquée ici et dans le widget
/// bannière.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads_config.dart';

/// Callback de récompense : appelé uniquement si l'utilisateur a regardé
/// la vidéo jusqu'au bout. L'appelant persiste `reward.unlockedUntil`
/// pour le thème premium choisi.
typedef OnThemeUnlockReward = void Function(ThemeUnlockReward reward);

class AdsService {
  AdsService({AdsConfig config = const AdsConfig()}) : _config = config;

  /// Instance partagée par défaut (configuration de test tant que les
  /// vrais identifiants AdMob n'ont pas été fournis par Mustapha).
  static final AdsService instance = AdsService();

  final AdsConfig _config;

  AdsConfig get config => _config;

  final ValueNotifier<AdsConsentStatus> _consentStatus =
      ValueNotifier<AdsConsentStatus>(AdsConsentStatus.unknown);

  /// État de consentement courant, écoutable par l'UI.
  /// Démarre à [AdsConsentStatus.unknown] : aucune pub avant [initialize].
  ValueListenable<AdsConsentStatus> get consentStatus => _consentStatus;

  bool _sdkInitialized = false;
  bool _initializing = false;
  RewardedAd? _rewardedAd;
  bool _rewardedLoading = false;

  /// Le SDK est-il initialisé et le consentement permet-il des demandes ?
  bool get canRequestAds =>
      _sdkInitialized && AdPolicy.canRequestAds(_consentStatus.value);

  /// Requête publicitaire respectant le statut de consentement :
  /// refus explicite → `nonPersonalizedAds: true`. Dans le flux UMP
  /// standard, le refus est en plus encodé dans les signaux TCF que le
  /// SDK lit lui-même : la personnalisation suit toujours le choix réel
  /// de l'utilisateur, jamais un contournement.
  AdRequest buildAdRequest() => AdRequest(
        nonPersonalizedAds:
            AdPolicy.requiresNonPersonalizedAds(_consentStatus.value)
                ? true
                : null,
      );

  /// À appeler une fois au démarrage (après le premier frame, jamais en
  /// bloquant l'écran de lancement) :
  ///   1. demande la mise à jour des informations de consentement UMP ;
  ///   2. si un formulaire est requis et disponible, le charge et l'affiche ;
  ///   3. initialise le SDK seulement si les demandes sont permises.
  ///
  /// Ne lève jamais : en cas d'échec UMP/réseau, l'application continue
  /// sans publicité et le statut reste restrictif.
  Future<void> initialize() async {
    if (_initializing || _sdkInitialized) return;
    if (!_config.isReady) {
      // Production non configurée : fail-safe, aucune demande.
      debugPrint('AdsService: identifiants absents, publicités désactivées.');
      return;
    }
    _initializing = true;
    try {
      await _gatherConsent().timeout(const Duration(seconds: 15));
      if (await ConsentInformation.instance.canRequestAds()) {
        await MobileAds.instance
            .initialize()
            .timeout(const Duration(seconds: 15));
        _sdkInitialized = true;
      }
      await _refreshConsentStatus();
    } catch (e) {
      debugPrint('AdsService: initialisation sans publicité ($e).');
    } finally {
      _initializing = false;
    }
  }

  /// Flux UMP : mise à jour des informations, puis formulaire si requis.
  Future<void> _gatherConsent() {
    final completer = Completer<void>();
    final params = ConsentRequestParameters(
      // Application tout public, pas destinée aux enfants.
      tagForUnderAgeOfConsent: false,
    );
    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        // Succès : afficher le formulaire seulement s'il est requis.
        try {
          final status = await ConsentInformation.instance.getConsentStatus();
          final formAvailable =
              await ConsentInformation.instance.isConsentFormAvailable();
          if (status == ConsentStatus.required && formAvailable) {
            await _loadAndShowConsentForm();
          }
        } catch (e) {
          debugPrint('AdsService: formulaire UMP non affiché ($e).');
        }
        if (!completer.isCompleted) completer.complete();
      },
      (FormError error) {
        // Échec (réseau, configuration AdMob incomplète…) : on continue
        // sans forcer ; canRequestAds() décidera, statut restrictif.
        debugPrint(
          'AdsService: échec UMP ${error.errorCode} ${error.message}',
        );
        if (!completer.isCompleted) completer.complete();
      },
    );
    return completer.future;
  }

  Future<void> _loadAndShowConsentForm() {
    final completer = Completer<void>();
    ConsentForm.loadConsentForm(
      (ConsentForm form) {
        form.show((FormError? error) {
          // Fermeture du formulaire, quel que soit le choix exprimé :
          // acceptation, refus (→ signaux TCF non-personnalisés) ou erreur.
          if (error != null) {
            debugPrint(
              'AdsService: formulaire UMP fermé avec erreur '
              '${error.errorCode} ${error.message}',
            );
          }
          if (!completer.isCompleted) completer.complete();
        });
      },
      (FormError error) {
        debugPrint(
          'AdsService: chargement du formulaire UMP impossible '
          '${error.errorCode} ${error.message}',
        );
        if (!completer.isCompleted) completer.complete();
      },
    );
    return completer.future;
  }

  Future<void> _refreshConsentStatus() async {
    final status = await ConsentInformation.instance.getConsentStatus();
    _consentStatus.value = switch (status) {
      ConsentStatus.obtained => AdsConsentStatus.obtained,
      ConsentStatus.notRequired => AdsConsentStatus.notRequired,
      ConsentStatus.required => AdsConsentStatus.required,
      ConsentStatus.unknown => AdsConsentStatus.unknown,
    };
  }

  /// `true` si un point d'entrée « Options de confidentialité » doit être
  /// proposé dans les réglages (exigence UMP en zone réglementée).
  Future<bool> isPrivacyOptionsRequired() async {
    final status =
        await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    return status == PrivacyOptionsRequirementStatus.required;
  }

  /// Rouvre le formulaire d'options de confidentialité UMP (depuis les
  /// réglages), puis met à jour le statut exposé à l'UI.
  Future<void> showPrivacyOptionsForm() async {
    final completer = Completer<void>();
    try {
      await ConsentForm.showPrivacyOptionsForm((FormError? error) {
        if (error != null) {
          debugPrint(
            'AdsService: options de confidentialité '
            '${error.errorCode} ${error.message}',
          );
        }
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future.timeout(const Duration(seconds: 60));
      await _refreshConsentStatus();
    } on Object catch (e) {
      debugPrint('AdsService: options de confidentialité indisponibles ($e).');
    }
  }

  // ---------------------------------------------------------------------
  // Rewarded facultatif — déblocage d'un thème premium pendant 24 h.
  // Jamais forcé : [showRewarded] exige un tap explicite de l'utilisateur
  // ([userInitiated] = true), hors session, et jamais pour Premium.
  // ---------------------------------------------------------------------

  /// Une vidéo récompensée est-elle chargée et prête à être proposée ?
  bool get isRewardedReady => _rewardedAd != null;

  /// Précharge une vidéo récompensée (à appeler quand l'offre devient
  /// visible, ex. écran de choix de thème). Sans effet si la politique
  /// interdit les demandes ou si une vidéo est déjà prête/en cours.
  void preloadRewarded({required bool isPremium}) {
    if (isPremium || !canRequestAds) return;
    if (_rewardedAd != null || _rewardedLoading) return;
    final unitId = _config.rewardedUnitId;
    if (unitId == null) return;
    _rewardedLoading = true;
    try {
      RewardedAd.load(
        adUnitId: unitId,
        request: buildAdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _rewardedLoading = false;
            _rewardedAd = ad;
          },
          onAdFailedToLoad: (LoadAdError error) {
            _rewardedLoading = false;
            _rewardedAd = null;
            debugPrint(
              'AdsService: rewarded non chargé '
              '${error.code} ${error.message}',
            );
          },
        ),
      );
    } on Object catch (e) {
      _rewardedLoading = false;
      _rewardedAd = null;
      debugPrint('AdsService: rewarded non chargé ($e).');
    }
  }

  /// Affiche la vidéo récompensée préchargée.
  ///
  /// Retourne `true` si la vidéo a été affichée. [onReward] n'est appelé
  /// que si l'utilisateur regarde jusqu'au bout : c'est lui qui débloque
  /// le thème premium pour 24 h (voir [ThemeUnlockReward]).
  /// [onUnavailable] est appelé si la politique interdit l'affichage ou
  /// si aucune vidéo n'est prête (un préchargement est alors relancé).
  Future<bool> showRewarded({
    required bool isPremium,
    required bool isInSession,
    required bool userInitiated,
    required OnThemeUnlockReward onReward,
    VoidCallback? onUnavailable,
  }) async {
    final allowed = AdPolicy.canShowRewarded(
      isPremium: isPremium,
      isInSession: isInSession,
      consentStatus: _consentStatus.value,
      userInitiated: userInitiated,
    );
    final ad = _rewardedAd;
    if (!allowed || !canRequestAds || ad == null) {
      if (allowed) preloadRewarded(isPremium: isPremium);
      onUnavailable?.call();
      return false;
    }
    _rewardedAd = null;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (RewardedAd ad) {
        ad.dispose();
        preloadRewarded(isPremium: isPremium);
      },
      onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
        debugPrint(
          'AdsService: rewarded non affiché ${error.code} ${error.message}',
        );
        ad.dispose();
        preloadRewarded(isPremium: isPremium);
        onUnavailable?.call();
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          onReward(ThemeUnlockReward.earnedAt(DateTime.now().toUtc()));
        },
      );
    } on Object catch (e) {
      debugPrint('AdsService: rewarded non affiché ($e).');
      onUnavailable?.call();
      return false;
    }
    return true;
  }

  /// Libère la vidéo préchargée (ex. passage en Premium).
  void disposeRewarded() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
  }
}
