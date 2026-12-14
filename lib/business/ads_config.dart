/// Configuration AdMob + politique publicitaire de NOVA Relax Studio.
///
/// Fichier 100 % Dart pur (aucun import Flutter ni google_mobile_ads) :
/// la politique est testable unitairement sans plugin, et ce fichier peut
/// être importé partout sans effet de bord.
///
/// RÈGLE ABSOLUE — IDENTIFIANTS :
/// seuls les identifiants de TEST officiels de Google sont présents ici.
/// Aucun identifiant de production n'est inventé : les champs de production
/// restent `null` tant que Mustapha n'a pas fourni les vrais identifiants
/// depuis son compte AdMob. Tant qu'ils sont `null` et que [AdsConfig.useTestAds]
/// vaut `false`, aucune publicité n'est demandée (fail-safe).
///
/// Ce que Mustapha devra fournir (compte AdMob, application Android) :
///   1. l'App ID AdMob      (format `ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY`)
///      → à placer dans AndroidManifest.xml (meta-data
///        `com.google.android.gms.ads.APPLICATION_ID`) par l'agent 12,
///        et dans [AdsConfig.productionAndroidAppId] ci-dessous ;
///   2. l'ad unit ID bannière   (format `ca-app-pub-.../ZZZZZZZZZZ`)
///      → [AdsConfig.productionBannerUnitId] ;
///   3. l'ad unit ID rewarded   (format `ca-app-pub-.../ZZZZZZZZZZ`)
///      → [AdsConfig.productionRewardedUnitId].
/// Puis passer [AdsConfig.useTestAds] à `false` pour la release.
library;

/// État de consentement UMP, vu par la politique publicitaire.
///
/// Mappé depuis `ConsentStatus` de google_mobile_ads dans `ads_service.dart`.
/// [refused] n'est pas exposé tel quel par le plugin : un refus dans le
/// formulaire UMP se traduit par des signaux TCF transmis automatiquement
/// au SDK (publicités non personnalisées). La valeur existe pour que la
/// politique couvre explicitement ce cas et reste testable.
enum AdsConsentStatus {
  /// Statut pas encore connu (UMP non interrogé ou échec) : aucune demande.
  unknown,

  /// Consentement requis mais pas encore recueilli : aucune demande.
  required,

  /// Consentement recueilli : demandes autorisées, personnalisation selon
  /// les choix exprimés dans le formulaire UMP (signaux TCF du SDK).
  obtained,

  /// Consentement non requis (hors zone réglementée) : demandes autorisées.
  notRequired,

  /// Refus explicite : demandes autorisées en non-personnalisé uniquement.
  refused,
}

/// Configuration centralisée des identifiants publicitaires.
class AdsConfig {
  const AdsConfig({
    this.useTestAds = true,
    this.productionAndroidAppId,
    this.productionBannerUnitId,
    this.productionRewardedUnitId,
  });

  /// `true` = identifiants de test Google (développement, captures, QA).
  /// À passer à `false` uniquement quand les vrais IDs sont renseignés.
  final bool useTestAds;

  /// App ID AdMob Android de production — À FOURNIR PAR MUSTAPHA.
  /// Doit aussi être déclaré dans AndroidManifest.xml (agent 12) :
  /// `<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID"
  ///             android:value="ca-app-pub-...~..."/>`
  final String? productionAndroidAppId;

  /// Ad unit ID bannière de production — À FOURNIR PAR MUSTAPHA.
  final String? productionBannerUnitId;

  /// Ad unit ID rewarded de production — À FOURNIR PAR MUSTAPHA.
  final String? productionRewardedUnitId;

  // --- Identifiants de TEST officiels Google (documentation AdMob) ---
  // https://developers.google.com/admob/android/test-ads
  /// App ID de test Android officiel (à mettre dans le manifest en dev).
  static const String testAndroidAppId =
      'ca-app-pub-3940256099942544~3347511713';

  /// App ID de test iOS officiel (si une cible iOS est ajoutée un jour).
  static const String testIosAppId = 'ca-app-pub-3940256099942544~1458002511';

  /// Ad unit ID bannière de test officiel.
  static const String testBannerUnitId =
      'ca-app-pub-3940256099942544/6300978111';

  /// Ad unit ID rewarded de test officiel.
  static const String testRewardedUnitId =
      'ca-app-pub-3940256099942544/5224354917';

  /// App ID Android effectif, ou `null` si la production n'est pas prête.
  String? get androidAppId =>
      useTestAds ? testAndroidAppId : productionAndroidAppId;

  /// Ad unit bannière effectif, ou `null` → bannière désactivée.
  String? get bannerUnitId =>
      useTestAds ? testBannerUnitId : productionBannerUnitId;

  /// Ad unit rewarded effectif, ou `null` → rewarded désactivé.
  String? get rewardedUnitId =>
      useTestAds ? testRewardedUnitId : productionRewardedUnitId;

  /// `true` seulement si tous les identifiants nécessaires sont présents.
  bool get isReady =>
      androidAppId != null && bannerUnitId != null && rewardedUnitId != null;
}

/// Politique publicitaire — fonctions pures, sans état, testées dans
/// `test/ads_policy_test.dart`.
///
/// Principes NOVA (expérience de relaxation, jamais d'interruption) :
///  - Premium = zéro publicité, sans exception ;
///  - bannière adaptative sur l'écran d'accueil uniquement ;
///  - jamais pendant une session d'expérience ;
///  - jamais au lancement de l'application ;
///  - rewarded uniquement à l'initiative explicite de l'utilisateur,
///    jamais forcé, jamais pendant une session ;
///  - consentement UMP respecté : pas de demande tant que le statut
///    l'interdit, refus = non-personnalisé uniquement.
abstract final class AdPolicy {
  /// Peut-on demander une publicité (bannière ou rewarded) avec ce statut ?
  ///
  /// `unknown` / `required` → non : on attend la résolution UMP.
  /// `refused` → oui, mais uniquement en non-personnalisé
  /// (voir [requiresNonPersonalizedAds]).
  static bool canRequestAds(AdsConsentStatus consentStatus) =>
      switch (consentStatus) {
        AdsConsentStatus.obtained ||
        AdsConsentStatus.notRequired ||
        AdsConsentStatus.refused =>
          true,
        AdsConsentStatus.unknown || AdsConsentStatus.required => false,
      };

  /// La demande doit-elle être forcée en non-personnalisée ?
  ///
  /// Vrai après un refus explicite. Dans le flux UMP standard, le refus est
  /// déjà encodé dans les signaux TCF que le SDK lit lui-même ; ce drapeau
  /// est une ceinture de sécurité supplémentaire quand le refus est connu.
  static bool requiresNonPersonalizedAds(AdsConsentStatus consentStatus) =>
      consentStatus == AdsConsentStatus.refused;

  /// Les publicités personnalisées sont-elles permises par ce statut ?
  static bool personalizedAdsAllowed(AdsConsentStatus consentStatus) =>
      consentStatus == AdsConsentStatus.obtained ||
      consentStatus == AdsConsentStatus.notRequired;

  /// La bannière d'accueil peut-elle être affichée ?
  ///
  /// [isHomeScreen] doit valoir `true` uniquement sur l'écran d'accueil :
  /// aucun autre écran (session, réglages, sélection de thème…) n'affiche
  /// de bannière. [isLaunch] couvre l'écran de démarrage / première frame.
  static bool canShowBanner({
    required bool isPremium,
    required bool isInSession,
    required AdsConsentStatus consentStatus,
    required bool isLaunch,
    required bool isHomeScreen,
  }) {
    if (isPremium) return false; // Premium = zéro pub.
    if (isInSession) return false; // Jamais pendant une session.
    if (isLaunch) return false; // Jamais au lancement.
    if (!isHomeScreen) return false; // Accueil uniquement.
    return canRequestAds(consentStatus);
  }

  /// La vidéo récompensée peut-elle être proposée / affichée ?
  ///
  /// [userInitiated] doit valoir `true` uniquement après un tap explicite
  /// de l'utilisateur sur le bouton d'offre (« Débloquer 24 h ») :
  /// un rewarded n'est jamais déclenché automatiquement ni forcé.
  static bool canShowRewarded({
    required bool isPremium,
    required bool isInSession,
    required AdsConsentStatus consentStatus,
    required bool userInitiated,
  }) {
    if (isPremium) return false; // Premium = zéro pub, rewarded compris.
    if (isInSession) return false; // Jamais pendant une session.
    if (!userInitiated) return false; // Jamais forcé.
    return canRequestAds(consentStatus);
  }
}

/// Récompense réelle du rewarded : déblocage temporaire d'UN thème premium
/// pendant 24 heures. Le service publicitaire ne connaît pas les thèmes :
/// il remet cet objet au callback `onReward`, et l'appelant persiste
/// [unlockedUntil] (ex. SharedPreferences) pour le thème choisi.
class ThemeUnlockReward {
  const ThemeUnlockReward({required this.unlockedUntil});

  /// Durée du déblocage accordé par un rewarded regardé jusqu'au bout.
  static const Duration unlockDuration = Duration(hours: 24);

  /// Instant (UTC de préférence) jusqu'auquel le thème reste débloqué.
  final DateTime unlockedUntil;

  /// Crée la récompense à partir de l'instant où elle est gagnée.
  factory ThemeUnlockReward.earnedAt(DateTime now) =>
      ThemeUnlockReward(unlockedUntil: now.add(unlockDuration));

  /// Le déblocage est-il encore actif à l'instant [now] ?
  bool isActiveAt(DateTime now) => now.isBefore(unlockedUntil);
}
