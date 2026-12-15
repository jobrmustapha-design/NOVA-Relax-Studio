/// Service AdMob + UMP (User Messaging Platform) de NOVA Relax Studio.
///
/// Responsabilités :
///  1. recueillir le consentement UMP AVANT toute demande publicitaire
///     (flux inchangé : aucun contournement, refus = non-personnalisé
///     via les signaux TCF du SDK) ;
///  2. initialiser le SDK Google Mobile Ads une fois le consentement
///     résolu ;
///  3. exposer un état honnête et écoutable à l'UI (consentement,
///     chargement, échec) pour que chaque bouton réponde toujours
///     quelque chose de vrai ;
///  4. charger et afficher la vidéo récompensée facultative, dont la
///     récompense réelle est l'aperçu d'une expérience Premium pour
///     une séance (voir [PreviewReward]).
///
/// ## Cause du bug « clic pub sans réponse » (Redmi, 15/12/2026)
///
/// Trois défauts se combinaient, tous corrigés ici :
///  1. `initialize()` mettait un timeout de 15 s sur TOUT le flux de
///     consentement, formulaire compris : si l'utilisateur lisait le
///     formulaire UMP plus de 15 s (ou si le réseau traînait), le
///     timeout jetait, le SDK n'était jamais initialisé, le statut de
///     consentement n'était jamais rafraîchi et aucune pub ne pouvait
///     plus se charger de la session — sans aucun réessai possible.
///  2. La bannière, en cas d'échec de chargement, se masquait
///     définitivement (`_failed` sans retour) au bas d'une longue
///     liste défilante : invisible, donc incliquable.
///  3. Le bouton rewarded, si la vidéo n'était pas préchargée,
///     répondait par un message d'erreur d'achat générique et
///     relançait un préchargement en silence : impression de clic
///     mort. Désormais le clic charge la vidéo en montrant l'état,
///     puis l'affiche ; l'échec est dit honnêtement.
///
/// Aucune publicité n'est demandée si la configuration n'est pas
/// prête (identifiants de production absents et mode test désactivé),
/// si le consentement l'interdit, ou pour un niveau sans pub —
/// voir [AdPolicy] dans `ads_config.dart`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads_config.dart';

/// Callback de récompense : appelé uniquement si l'utilisateur a
/// regardé la vidéo jusqu'au bout (`onUserEarnedReward` du SDK).
typedef OnPreviewReward = void Function(PreviewReward reward);

/// État global du service publicitaire, pour l'UI.
enum AdsServiceState {
  /// Pas encore démarré.
  notStarted,

  /// Consentement UMP en cours de résolution.
  gatheringConsent,

  /// Consentement requis et pas encore recueilli : aucune demande,
  /// l'UI propose de rouvrir le choix.
  consentRequired,

  /// SDK initialisé, demandes permises.
  ready,

  /// Échec (réseau, configuration) : réessai possible.
  failed,
}

/// État de la vidéo récompensée, pour l'UI du bouton d'aperçu.
enum RewardedState {
  idle,
  loading,
  ready,
  showing,
  failed,
}

/// Raison honnête d'un rewarded indisponible, localisée par l'UI.
enum RewardedUnavailable {
  /// Politique : niveau sans pub, session en cours, pas de tap.
  notAllowed,

  /// Consentement non résolu.
  consent,

  /// Chargement ou affichage en échec (réseau, pas de remplissage).
  loadFailed,
}

class AdsService {
  AdsService({AdsConfig config = const AdsConfig()}) : _config = config;

  /// Instance partagée par défaut (identifiants de TEST Google tant
  /// que les vrais identifiants AdMob n'ont pas été fournis).
  static final AdsService instance = AdsService();

  final AdsConfig _config;

  AdsConfig get config => _config;

  final ValueNotifier<AdsConsentStatus> _consentStatus =
      ValueNotifier<AdsConsentStatus>(AdsConsentStatus.unknown);

  /// État de consentement courant, écoutable par l'UI.
  ValueListenable<AdsConsentStatus> get consentStatus => _consentStatus;

  final ValueNotifier<AdsServiceState> _state =
      ValueNotifier<AdsServiceState>(AdsServiceState.notStarted);

  /// État du service (démarrage, consentement, prêt, échec).
  ValueListenable<AdsServiceState> get state => _state;

  final ValueNotifier<RewardedState> _rewardedState =
      ValueNotifier<RewardedState>(RewardedState.idle);

  /// État de la vidéo récompensée (chargement, prête, échec).
  ValueListenable<RewardedState> get rewardedState => _rewardedState;

  bool _sdkInitialized = false;
  Future<void>? _initializing;
  RewardedAd? _rewardedAd;
  Future<bool>? _rewardedLoading;

  /// Le SDK est-il initialisé et le consentement permet-il des demandes ?
  bool get canRequestAds =>
      _sdkInitialized && AdPolicy.canRequestAds(_consentStatus.value);

  /// Requête publicitaire respectant le statut de consentement :
  /// refus explicite → `nonPersonalizedAds: true`. Dans le flux UMP
  /// standard, le refus est en plus encodé dans les signaux TCF que le
  /// SDK lit lui-même.
  AdRequest buildAdRequest() => AdRequest(
        nonPersonalizedAds:
            AdPolicy.requiresNonPersonalizedAds(_consentStatus.value)
                ? true
                : null,
      );

  /// Démarre (ou redémarre après échec) consentement + SDK.
  ///
  /// À appeler après le premier frame, jamais en bloquant le
  /// lancement. Réentrant : les appels simultanés partagent le même
  /// futur ; après un échec ou un consentement resté requis, un
  /// nouvel appel réessaie réellement (c'est le bouton « Choisir /
  /// Réessayer » de l'UI). Ne lève jamais.
  ///
  /// Aucun timeout ne couvre l'affichage du formulaire UMP :
  /// l'utilisateur prend le temps qu'il faut pour choisir. Seule la
  /// demande réseau d'informations de consentement est bornée, et
  /// son échec n'empêche ni le rafraîchissement du statut ni un
  /// réessai ultérieur.
  Future<void> initialize() {
    if (_sdkInitialized && canRequestAds) return Future<void>.value();
    final running = _initializing;
    if (running != null) return running;
    final future = _initialize();
    _initializing = future;
    return future.whenComplete(() {
      if (identical(_initializing, future)) _initializing = null;
    });
  }

  Future<void> _initialize() async {
    if (!_config.isReady) {
      // Production non configurée : fail-safe, aucune demande.
      debugPrint('AdsService: identifiants absents, publicités désactivées.');
      _state.value = AdsServiceState.failed;
      return;
    }
    _state.value = AdsServiceState.gatheringConsent;
    try {
      await _gatherConsent();
    } on Object catch (e) {
      debugPrint('AdsService: consentement non résolu ($e).');
    }
    // Toujours rafraîchir le statut, même après échec : l'UI doit
    // savoir si elle attend un choix ou peut charger.
    try {
      await _refreshConsentStatus();
    } on Object catch (e) {
      debugPrint('AdsService: statut de consentement illisible ($e).');
    }
    try {
      if (!_sdkInitialized &&
          await ConsentInformation.instance.canRequestAds()) {
        await MobileAds.instance.initialize();
        _sdkInitialized = true;
        debugPrint('AdsService: SDK initialisé, demandes permises '
            '(consentement ${_consentStatus.value.name}).');
      }
    } on Object catch (e) {
      debugPrint('AdsService: SDK non initialisé ($e).');
    }
    _state.value = canRequestAds
        ? AdsServiceState.ready
        : (_consentStatus.value == AdsConsentStatus.required ||
                _consentStatus.value == AdsConsentStatus.unknown)
            ? AdsServiceState.consentRequired
            : AdsServiceState.failed;
  }

  /// Flux UMP inchangé : mise à jour des informations (bornée à
  /// 15 s, c'est du réseau), puis formulaire si requis et disponible
  /// (sans timeout : c'est le choix de l'utilisateur).
  Future<void> _gatherConsent() async {
    final completer = Completer<void>();
    final params = ConsentRequestParameters(
      // Application tout public, pas destinée aux enfants.
      tagForUnderAgeOfConsent: false,
    );
    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () {
        if (!completer.isCompleted) completer.complete();
      },
      (FormError error) {
        debugPrint(
          'AdsService: échec UMP ${error.errorCode} ${error.message}',
        );
        if (!completer.isCompleted) completer.complete();
      },
    );
    await completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        debugPrint('AdsService: informations UMP trop lentes, '
            'statut relu tel quel, réessai possible.');
      },
    );
    final status = await ConsentInformation.instance.getConsentStatus();
    final formAvailable =
        await ConsentInformation.instance.isConsentFormAvailable();
    if (status == ConsentStatus.required && formAvailable) {
      await _loadAndShowConsentForm();
    } else if (status == ConsentStatus.required) {
      // Cas probable avec l'App ID de test : aucun message UMP n'est
      // configuré pour cette application côté AdMob, donc aucun
      // formulaire à montrer et consentement bloqué à « requis ».
      // On le dit dans les logs et l'UI ; la correction durable est
      // la création de l'app + message UMP dans le compte AdMob de
      // Mustapha, pas un contournement du consentement.
      debugPrint('AdsService: consentement requis mais aucun '
          'formulaire UMP disponible (message UMP non configuré '
          'côté AdMob pour cet App ID).');
    }
  }

  Future<void> _loadAndShowConsentForm() {
    final completer = Completer<void>();
    ConsentForm.loadConsentForm(
      (ConsentForm form) {
        form.show((FormError? error) {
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

  /// `true` si un point d'entrée « Options de confidentialité » doit
  /// être proposé dans les réglages (exigence UMP).
  Future<bool> isPrivacyOptionsRequired() async {
    final status =
        await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    return status == PrivacyOptionsRequirementStatus.required;
  }

  /// Rouvre le formulaire d'options de confidentialité UMP (depuis
  /// les réglages), puis met à jour le statut et réinitialise si le
  /// nouveau choix permet les demandes.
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
      await completer.future;
      await _refreshConsentStatus();
      if (canRequestAds || !_sdkInitialized) {
        await initialize();
      }
    } on Object catch (e) {
      debugPrint('AdsService: options de confidentialité indisponibles ($e).');
    }
  }

  // -------------------------------------------------------------------
  // Rewarded facultatif — aperçu d'une expérience Premium, une séance.
  // Jamais forcé : tap explicite, hors session, jamais pour un niveau
  // sans pub. Le clic charge si besoin, en montrant l'état.
  // -------------------------------------------------------------------

  /// Une vidéo récompensée est-elle chargée et prête ?
  bool get isRewardedReady => _rewardedAd != null;

  /// Précharge en arrière-plan (offre devenue visible). Sans effet
  /// si la politique interdit les demandes.
  void preloadRewarded({required bool isPremium}) {
    if (isPremium || !canRequestAds) return;
    unawaited(_loadRewarded());
  }

  /// Charge la vidéo si besoin ; `true` si elle est prête à montrer.
  /// Les appels simultanés partagent le même chargement.
  Future<bool> _loadRewarded() {
    if (_rewardedAd != null) return Future<bool>.value(true);
    final running = _rewardedLoading;
    if (running != null) return running;
    final unitId = _config.rewardedUnitId;
    if (unitId == null || !canRequestAds) {
      _rewardedState.value = RewardedState.failed;
      return Future<bool>.value(false);
    }
    _rewardedState.value = RewardedState.loading;
    final completer = Completer<bool>();
    try {
      RewardedAd.load(
        adUnitId: unitId,
        request: buildAdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _rewardedAd = ad;
            _rewardedState.value = RewardedState.ready;
            debugPrint('AdsService: rewarded chargé (unité de test).');
            if (!completer.isCompleted) completer.complete(true);
          },
          onAdFailedToLoad: (LoadAdError error) {
            _rewardedAd = null;
            _rewardedState.value = RewardedState.failed;
            debugPrint(
              'AdsService: rewarded non chargé '
              '${error.code} ${error.message}',
            );
            if (!completer.isCompleted) completer.complete(false);
          },
        ),
      );
    } on Object catch (e) {
      _rewardedAd = null;
      _rewardedState.value = RewardedState.failed;
      debugPrint('AdsService: rewarded non chargé ($e).');
      if (!completer.isCompleted) completer.complete(false);
    }
    final future = completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _rewardedState.value = RewardedState.failed;
        debugPrint('AdsService: rewarded trop lent à charger.');
        return false;
      },
    );
    _rewardedLoading = future;
    return future.whenComplete(() {
      if (identical(_rewardedLoading, future)) _rewardedLoading = null;
    });
  }

  /// Affiche la vidéo récompensée, en la chargeant d'abord si elle
  /// n'est pas prête (le clic répond toujours : état de chargement
  /// via [rewardedState], puis vidéo ou échec honnête).
  ///
  /// [onReward] n'est appelé que si l'utilisateur regarde jusqu'au
  /// bout. [onDismissed] est appelé à la fermeture, récompense
  /// gagnée ou non ([rewardEarned] le dit). [onUnavailable] reçoit
  /// la raison si rien n'a pu être montré.
  Future<bool> showRewarded({
    required bool isPremium,
    required bool isInSession,
    required bool userInitiated,
    required OnPreviewReward onReward,
    void Function(bool rewardEarned)? onDismissed,
    void Function(RewardedUnavailable reason)? onUnavailable,
  }) async {
    final allowed = AdPolicy.canShowRewarded(
      isPremium: isPremium,
      isInSession: isInSession,
      consentStatus: _consentStatus.value,
      userInitiated: userInitiated,
    );
    if (!allowed) {
      onUnavailable?.call(
        AdPolicy.canRequestAds(_consentStatus.value)
            ? RewardedUnavailable.notAllowed
            : RewardedUnavailable.consent,
      );
      return false;
    }
    if (!canRequestAds) {
      // Consentement résolu mais SDK pas prêt (échec réseau passé) :
      // un réessai d'initialisation avant de déclarer l'échec.
      await initialize();
      if (!canRequestAds) {
        onUnavailable?.call(RewardedUnavailable.consent);
        return false;
      }
    }
    if (_rewardedAd == null) {
      final loaded = await _loadRewarded();
      if (!loaded || _rewardedAd == null) {
        onUnavailable?.call(RewardedUnavailable.loadFailed);
        return false;
      }
    }
    final ad = _rewardedAd!;
    _rewardedAd = null;
    _rewardedState.value = RewardedState.showing;
    var rewardEarned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (RewardedAd ad) {
        ad.dispose();
        _rewardedState.value = RewardedState.idle;
        onDismissed?.call(rewardEarned);
        preloadRewarded(isPremium: isPremium);
      },
      onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
        debugPrint(
          'AdsService: rewarded non affiché ${error.code} ${error.message}',
        );
        ad.dispose();
        _rewardedState.value = RewardedState.failed;
        onUnavailable?.call(RewardedUnavailable.loadFailed);
        preloadRewarded(isPremium: isPremium);
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          rewardEarned = true;
          onReward(PreviewReward(earnedAt: DateTime.now()));
        },
      );
    } on Object catch (e) {
      debugPrint('AdsService: rewarded non affiché ($e).');
      _rewardedState.value = RewardedState.failed;
      onUnavailable?.call(RewardedUnavailable.loadFailed);
      return false;
    }
    return true;
  }

  /// Libère la vidéo préchargée (ex. passage à un niveau sans pub).
  void disposeRewarded() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _rewardedState.value = RewardedState.idle;
  }
}
