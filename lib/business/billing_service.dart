import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'entitlement.dart';
import 'products.dart';

/// Couche Google Play Billing de NOVA Relax Studio.
///
/// Architecture testable :
///
/// * [BillingGateway] — frontière avec le store. L'implémentation
///   réelle est [InAppPurchaseBillingGateway] (plugin officiel
///   `in_app_purchase` 3.x) ; les tests injectent un faux gateway,
///   aucun appel Play n'est nécessaire pour tester la logique.
/// * [BillingService] — logique métier : écoute du `purchaseStream`,
///   validation (voir `entitlement.dart`, locale provisoire en
///   attendant un backend), dérivation de l'[EntitlementState],
///   acknowledge via `completePurchase`, restauration.
/// * Erreurs typées [BillingException] : l'UI distingue indisponible,
///   produit introuvable, annulation, échec Play, validation rejetée.
///
/// Dépendances pubspec requises (ajoutées par l'agent d'intégration) :
/// `in_app_purchase: ^3.3.2` et, ce fichier important directement les
/// types Android (`GooglePlayProductDetails`, `offerToken`,
/// `subscriptionOfferDetails`), `in_app_purchase_android: ^0.5.5` en
/// dépendance directe.

// ---------------------------------------------------------------------------
// Erreurs typées
// ---------------------------------------------------------------------------

/// Base des erreurs de facturation présentables à l'UI.
///
/// [message] est technique (journalisation / débogage) ; l'UI affiche
/// ses propres textes localisés selon le type concret.
sealed class BillingException implements Exception {
  const BillingException(this.message, {this.code, this.cause});

  /// Message technique décrivant l'échec.
  final String message;

  /// Code store d'origine (`IAPError.code`, réponse Play…), si connu.
  final String? code;

  /// Erreur d'origine, si elle existe.
  final Object? cause;

  @override
  String toString() => '$runtimeType(${code == null ? '' : '$code: '}$message)';
}

/// Le store est injoignable ou le BillingClient indisponible
/// (pas de Play Store, compte non connecté, pays non couvert…).
final class BillingUnavailableException extends BillingException {
  const BillingUnavailableException([
    super.message = 'Google Play Billing indisponible sur cet appareil',
  ]);
}

/// La formule demandée n'est pas proposée par le store (produit ou
/// base plan pas encore créé/activé dans Play Console).
final class ProductNotFoundException extends BillingException {
  ProductNotFoundException(this.plan)
      : super(
          'offre introuvable pour ${plan.name} '
          '(${NovaProducts.byPlan(plan).productId}'
          '${NovaProducts.byPlan(plan).basePlanId == null ? '' : '/${NovaProducts.byPlan(plan).basePlanId}'})',
        );

  /// Formule introuvable.
  final PremiumPlan plan;
}

/// Le flux d'achat n'a pas pu être lancé (Play a refusé l'ouverture).
final class PurchaseLaunchException extends BillingException {
  const PurchaseLaunchException([
    super.message = 'le flux d\'achat n\'a pas pu être lancé',
  ]);
}

/// Play a signalé une erreur pendant l'achat ou la restauration.
final class PurchaseFailedException extends BillingException {
  const PurchaseFailedException(super.message, {super.code, super.cause});

  /// Construit depuis l'erreur du plugin.
  factory PurchaseFailedException.fromIapError(IAPError error) =>
      PurchaseFailedException(error.message, code: error.code, cause: error);
}

/// L'utilisateur a annulé le flux d'achat. Ce n'est pas un échec :
/// l'UI ne doit pas afficher d'erreur alarmante.
final class PurchaseCanceledException extends BillingException {
  const PurchaseCanceledException([
    super.message = 'achat annulé par l\'utilisateur',
  ]);
}

/// La validation d'un achat a été rejetée ou est indisponible.
final class PurchaseValidationException extends BillingException {
  const PurchaseValidationException(super.message, {super.code});

  /// Verdict à l'origine du rejet, si applicable.
  ValidationVerdictKind? get verdictKind => switch (code) {
        'invalid' => ValidationVerdictKind.invalid,
        'unavailable' => ValidationVerdictKind.unavailable,
        _ => null,
      };
}

/// La restauration / réinterrogation des achats possédés a échoué.
final class RestoreFailedException extends BillingException {
  const RestoreFailedException(super.message, {super.code, super.cause});
}

/// L'acknowledge (`completePurchase`) a échoué. Le droit reste accordé
/// (l'achat est validé) mais Play remboursera automatiquement un
/// achat non acquitté sous 3 jours : l'achat sera représenté au
/// prochain lancement et l'acknowledge retenté.
final class CompletePurchaseException extends BillingException {
  const CompletePurchaseException(super.message, {super.cause});
}

/// Erreur de facturation non classée.
final class UnknownBillingException extends BillingException {
  const UnknownBillingException(super.message, {super.code, super.cause});
}

// ---------------------------------------------------------------------------
// Événements
// ---------------------------------------------------------------------------

/// Nature d'un [BillingEvent].
enum BillingEventKind {
  /// Achat confirmé et validé : Premium actif.
  purchased,

  /// Achat restauré et validé (ou réconcilié au lancement).
  restored,

  /// Achat en attente de paiement ou de validation.
  pending,

  /// Flux d'achat annulé par l'utilisateur.
  canceled,

  /// Erreur (voir [BillingEvent.error]).
  error,
}

/// Événement de facturation à destination de l'UI (snackbar, état du
/// paywall…). L'état de droit durable reste [BillingService.entitlement].
class BillingEvent {
  const BillingEvent({
    required this.kind,
    required this.entitlement,
    this.productId,
    this.plan,
    this.error,
  });

  /// Nature de l'événement.
  final BillingEventKind kind;

  /// État du droit juste après l'événement.
  final EntitlementState entitlement;

  /// Produit concerné, si applicable.
  final String? productId;

  /// Formule concernée si elle est connue.
  final PremiumPlan? plan;

  /// Erreur typée si [kind] vaut [BillingEventKind.error] ou
  /// [BillingEventKind.canceled].
  final BillingException? error;

  @override
  String toString() => 'BillingEvent(${kind.name}, $productId, '
      'entitlement: ${entitlement.status.name}'
      '${error == null ? '' : ', error: $error'})';
}

// ---------------------------------------------------------------------------
// Gateway (frontière store, remplaçable en test)
// ---------------------------------------------------------------------------

/// Frontière minimale avec le store, injectable en test.
///
/// Toutes les méthodes lèvent des [BillingException] typées plutôt
/// que les erreurs brutes du plugin.
abstract interface class BillingGateway {
  /// Flux des mises à jour d'achat du store. À écouter dès le
  /// lancement, avant toute restauration, pour ne rien manquer.
  Stream<List<PurchaseDetails>> get purchaseStream;

  /// Vrai si le BillingClient est disponible sur l'appareil.
  Future<bool> isAvailable();

  /// Interroge le catalogue (abonnement + lifetime) et renvoie les
  /// offres achetable, une par formule trouvée.
  Future<ProductCatalog> queryProducts();

  /// Lance le flux d'achat natif pour [offer]. Renvoie `true` si le
  /// flux a été lancé ; le résultat arrive sur [purchaseStream].
  ///
  /// [applicationUserName] : identifiant de compte **opaque et haché**
  /// (jamais un e-mail en clair), si l'app a des comptes.
  Future<bool> buy(PremiumOffer offer, {String? applicationUserName});

  /// Demande au store de redélivrer les achats possédés sur
  /// [purchaseStream] avec le statut `restored`.
  Future<void> restorePurchases({String? applicationUserName});

  /// Renvoie directement les achats actuellement possédés selon Play
  /// (`queryPurchases` abonnements + one-time).
  ///
  /// C'est la source de réconciliation au lancement et lors d'une
  /// restauration : contrairement au flux, elle répond aussi quand il
  /// n'y a **aucun** achat, ce qui permet de détecter une expiration.
  Future<List<PurchaseDetails>> queryOwnedPurchases();

  /// Finalise un achat : acknowledge Play pour nos produits non
  /// consommables (abonnement et lifetime). Obligatoire sous 3 jours,
  /// sinon Play rembourse automatiquement.
  Future<void> completePurchase(PurchaseDetails purchase);
}

/// Implémentation réelle via le plugin officiel `in_app_purchase`.
///
/// Spécificités Android gérées ici :
/// * un abonnement donne un `GooglePlayProductDetails` **par offre**
///   (`subscriptionOfferDetails`) : on retient l'offre du base plan
///   `monthly` resp. `annual`, en préférant l'offre de base
///   (`offerId == null`) à une éventuelle offre promotionnelle, et on
///   conserve son `offerToken` ;
/// * l'achat passe par `GooglePlayPurchaseParam(offerToken: …)` et
///   `buyNonConsumable` pour les trois formules (jamais
///   `buyConsumable` : rien n'est consommé, tout est restaurable) ;
/// * `completePurchase` = `acknowledgePurchase` côté Play ;
/// * [queryOwnedPurchases] passe par l'addition Android
///   `queryPastPurchases` (`queryPurchases` inapp + subs).
class InAppPurchaseBillingGateway implements BillingGateway {
  InAppPurchaseBillingGateway([InAppPurchase? inAppPurchase])
      : _iap = inAppPurchase ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _iap.isAvailable();
    } on Object catch (error) {
      throw UnknownBillingException(
        'isAvailable a échoué',
        cause: error,
      );
    }
  }

  @override
  Future<ProductCatalog> queryProducts() async {
    final ProductDetailsResponse response;
    try {
      response = await _iap.queryProductDetails(NovaProducts.allIds);
    } on Object catch (error) {
      throw UnknownBillingException(
        'queryProductDetails a échoué',
        cause: error,
      );
    }
    final error = response.error;
    if (error != null && response.productDetails.isEmpty) {
      throw PurchaseFailedException.fromIapError(error);
    }
    return ProductCatalog(
      offers: _offersFrom(response.productDetails),
      notFoundIds: response.notFoundIDs,
    );
  }

  /// Associe chaque `ProductDetails` store à sa formule NOVA.
  List<PremiumOffer> _offersFrom(List<ProductDetails> detailsList) {
    final offers = <PremiumPlan, PremiumOffer>{};
    // Abonnements sans base plan identifiable (plateforme non Android
    // ou ancien plugin) : départagés ensuite par prix croissant.
    final unidentifiedSubscriptions = <ProductDetails>[];

    for (final details in detailsList) {
      if (NovaProducts.isLifetimeProduct(details.id)) {
        offers[PremiumPlan.lifetime] = PremiumOffer(
          plan: PremiumPlan.lifetime,
          details: details,
        );
        continue;
      }
      if (!NovaProducts.isSubscriptionProduct(details.id)) continue;

      final offer = _subscriptionOffer(details);
      if (offer == null) {
        unidentifiedSubscriptions.add(details);
        continue;
      }
      final existing = offers[offer.plan];
      // À base plan égal, préférer l'offre de base (sans promotion) :
      // prix récurrent prévisible, pas de phase d'introduction cachée.
      if (existing == null ||
          (existing.offerId != null && offer.offerId == null)) {
        offers[offer.plan] = offer;
      }
    }

    if (unidentifiedSubscriptions.isNotEmpty) {
      // Repli documenté : sans `subscriptionOfferDetails`, impossible
      // de connaître le base plan. L'app cible Android où l'information
      // existe ; ce repli ne sert qu'à ne pas planter ailleurs. Le
      // mensuel est l'offre la moins chère, l'annuel la suivante.
      unidentifiedSubscriptions
          .sort((a, b) => a.rawPrice.compareTo(b.rawPrice));
      const fallbackOrder = <PremiumPlan>[
        PremiumPlan.monthly,
        PremiumPlan.annual,
      ];
      var index = 0;
      for (final plan in fallbackOrder) {
        if (offers.containsKey(plan)) continue;
        if (index >= unidentifiedSubscriptions.length) break;
        offers[plan] = PremiumOffer(
          plan: plan,
          details: unidentifiedSubscriptions[index++],
        );
      }
    }

    return <PremiumOffer>[
      for (final plan in PremiumPlan.values)
        if (offers[plan] != null) offers[plan]!,
    ];
  }

  /// Construit l'offre d'abonnement d'un `GooglePlayProductDetails`,
  /// ou `null` si le base plan n'est ni `monthly` ni `annual`.
  PremiumOffer? _subscriptionOffer(ProductDetails details) {
    if (details is! GooglePlayProductDetails) return null;
    final index = details.subscriptionIndex;
    final offerDetailsList = details.productDetails.subscriptionOfferDetails;
    if (index == null ||
        offerDetailsList == null ||
        index < 0 ||
        index >= offerDetailsList.length) {
      return null;
    }
    final SubscriptionOfferDetailsWrapper offerDetails =
        offerDetailsList[index];
    final plan = NovaProducts.planForBasePlanId(offerDetails.basePlanId);
    if (plan == null) return null;

    final phases = offerDetails.pricingPhases;
    final recurringPhase = phases.isEmpty ? null : phases.last;
    // Phase d'introduction : plusieurs phases, ou première phase
    // gratuite / à cycle limité avant la phase récurrente infinie.
    final hasIntro = phases.length > 1;
    return PremiumOffer(
      plan: plan,
      details: details,
      basePlanId: offerDetails.basePlanId,
      offerId: offerDetails.offerId,
      offerToken: offerDetails.offerIdToken,
      billingPeriod: recurringPhase?.billingPeriod,
      recurringDisplayPrice: hasIntro ? recurringPhase?.formattedPrice : null,
      hasIntroductoryPhase: hasIntro,
    );
  }

  @override
  Future<bool> buy(
    PremiumOffer offer, {
    String? applicationUserName,
  }) async {
    try {
      final PurchaseParam param;
      if (offer.details is GooglePlayProductDetails ||
          offer.offerToken != null) {
        param = GooglePlayPurchaseParam(
          productDetails: offer.details,
          applicationUserName: applicationUserName,
          // Requis pour un abonnement, interdit pour le one-time :
          // l'offre lifetime a un offerToken null, donc conforme.
          offerToken: offer.offerToken,
        );
      } else {
        param = PurchaseParam(
          productDetails: offer.details,
          applicationUserName: applicationUserName,
        );
      }
      // Abonnement et lifetime sont non consommables : jamais de
      // consommation, restauration possible sur un autre appareil.
      return await _iap.buyNonConsumable(purchaseParam: param);
    } on Object catch (error) {
      throw PurchaseLaunchException(
        'buyNonConsumable a échoué pour ${offer.plan.name} : $error',
      );
    }
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    try {
      await _iap.restorePurchases(
        applicationUserName: applicationUserName,
      );
    } on InAppPurchaseException catch (error) {
      throw RestoreFailedException(
        error.message ?? 'restorePurchases a échoué',
        code: error.code,
        cause: error,
      );
    } on Object catch (error) {
      throw RestoreFailedException(
        'restorePurchases a échoué',
        cause: error,
      );
    }
  }

  @override
  Future<List<PurchaseDetails>> queryOwnedPurchases() async {
    InAppPurchaseAndroidPlatformAddition? addition;
    try {
      addition =
          _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition?>();
    } on TypeError {
      // Addition d'une autre plateforme (iOS/macOS) : le cast du
      // plugin lève au lieu de renvoyer null.
      addition = null;
    }
    if (addition == null) {
      // Hors Android, pas d'interrogation directe : on passe par la
      // restauration classique, les achats arrivent sur le flux.
      await restorePurchases();
      return const <PurchaseDetails>[];
    }
    final QueryPurchaseDetailsResponse response;
    try {
      response = await addition.queryPastPurchases();
    } on Object catch (error) {
      throw RestoreFailedException(
        'queryPastPurchases a échoué',
        cause: error,
      );
    }
    final error = response.error;
    if (error != null) {
      throw RestoreFailedException(
        error.message,
        code: error.code,
        cause: error,
      );
    }
    return response.pastPurchases;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    try {
      // Android : acknowledgePurchase. Sans acknowledge sous 3 jours,
      // Play rembourse automatiquement l'achat.
      await _iap.completePurchase(purchase);
    } on Object catch (error) {
      throw CompletePurchaseException(
        'completePurchase (acknowledge) a échoué pour '
        '${purchase.productID}',
        cause: error,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Service métier
// ---------------------------------------------------------------------------

/// Service de facturation : état Premium, catalogue, achats.
///
/// Cycle de vie attendu :
///
/// ```dart
/// final billing = BillingService(
///   gateway: InAppPurchaseBillingGateway(),
///   // validator: MonValidateurServeur(), // dès qu'un backend existe
/// );
/// await billing.initialize(); // écoute le flux, charge le catalogue,
///                             // réconcilie les achats possédés
/// // UI : billing.entitlement.isPremium, billing.catalog?.storePrices,
/// //      billing.buyPlan(PremiumPlan.annual), billing.restore()
/// // à la fermeture : billing.dispose()
/// ```
///
/// L'état Premium n'est **jamais** lu depuis un booléen persisté : il
/// est dérivé des achats validés (voir `entitlement.dart`).
class BillingService extends ChangeNotifier {
  BillingService({
    required BillingGateway gateway,
    PurchaseValidator validator = const LocalProvisionalValidator(),
    String? applicationUserName,
    DateTime Function()? clock,
  })  : _gateway = gateway,
        _validator = validator,
        _applicationUserName = applicationUserName,
        _clock = clock ?? DateTime.now;

  final BillingGateway _gateway;
  final PurchaseValidator _validator;
  final String? _applicationUserName;
  final DateTime Function() _clock;

  final StreamController<EntitlementState> _entitlementController =
      StreamController<EntitlementState>.broadcast();
  final StreamController<BillingEvent> _eventController =
      StreamController<BillingEvent>.broadcast();

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  /// Chaîne de traitement séquentiel des lots d'achats : évite les
  /// courses entre flux, restauration et réconciliation initiale.
  Future<void> _processing = Future<void>.value();

  EntitlementState _entitlement = EntitlementState.free();
  ProductCatalog? _catalog;
  bool _storeAvailable = false;
  bool _initialized = false;
  bool _disposed = false;

  /// Achats validés connus, par produit. Remplacés en bloc à chaque
  /// réconciliation (lancement / restauration) : ce que Play ne
  /// renvoie plus n'existe plus.
  final Map<String, ValidatedPurchase> _validated =
      <String, ValidatedPurchase>{};

  /// Produits dont l'achat est en attente (paiement différé ou
  /// validation serveur indisponible).
  final Set<String> _pendingProductIds = <String>{};

  /// Étiquette de session uniquement (« expiré » vs « gratuit »),
  /// jamais une preuve de droit, jamais persistée.
  bool _hadPremiumThisSession = false;

  /// État courant du droit Premium.
  EntitlementState get entitlement => _entitlement;

  /// Flux de l'état Premium : émet l'état courant à l'écoute, puis
  /// chaque changement.
  Stream<EntitlementState> get entitlementStream async* {
    yield _entitlement;
    yield* _entitlementController.stream;
  }

  /// Flux d'événements ponctuels (achat confirmé, annulation, erreur…)
  /// pour les retours UI. Ne remplace pas [entitlement].
  Stream<BillingEvent> get events => _eventController.stream;

  /// Dernier catalogue chargé, ou `null` avant [loadProducts].
  ProductCatalog? get catalog => _catalog;

  /// Vrai si le store a répondu disponible lors de l'initialisation.
  bool get storeAvailable => _storeAvailable;

  /// Vrai après un [initialize] réussi.
  bool get isInitialized => _initialized;

  /// Initialise le service : écoute du flux d'achats **d'abord**
  /// (pour ne manquer aucune redélivrance), vérification de
  /// disponibilité, chargement du catalogue, puis réconciliation des
  /// achats possédés (c'est elle qui accorde ou retire le Premium).
  ///
  /// Idempotent. Lève [BillingUnavailableException] si Play est
  /// indisponible ; l'app reste alors en mode gratuit et peut
  /// réessayer plus tard (le flux reste écouté).
  Future<void> initialize() async {
    if (_initialized) return;
    _purchaseSubscription ??= _gateway.purchaseStream.listen(
      (purchases) => _enqueue(() => _handlePurchases(purchases)),
      onError: (Object error) {
        _emitError(
          UnknownBillingException(
            'erreur du flux d\'achats',
            cause: error,
          ),
        );
      },
    );
    _storeAvailable = await _gateway.isAvailable();
    notifyListeners();
    if (!_storeAvailable) {
      throw const BillingUnavailableException();
    }
    await loadProducts();
    await _reconcileOwnedPurchases();
    _initialized = true;
    notifyListeners();
  }

  /// Variante démarrage de [initialize] qui ne lève JAMAIS.
  ///
  /// Sur un APK installé hors Play Store, ou tant que les produits
  /// n'existent pas dans Play Console, Play répond une erreur à
  /// `queryProductDetails`/`queryPastPurchases` : [initialize] lève
  /// alors, et un appel `unawaited` sans catch tue l'application au
  /// lancement (crash Redmi du 15/12/2026, V4.0.0). Ici l'échec est
  /// absorbé : l'app reste en mode gratuit, le flux d'achats reste
  /// écouté, un nouvel essai reste possible (paywall/restauration).
  /// Retourne `true` si l'initialisation a réussi.
  Future<bool> safeInitialize({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      await initialize().timeout(timeout);
      return true;
    } on Object catch (error) {
      _storeAvailable = false;
      notifyListeners();
      debugPrint('BillingService: démarrage sans store ($error).');
      return false;
    }
  }

  /// Charge (ou recharge) le catalogue store.
  Future<ProductCatalog> loadProducts() async {
    final catalog = await _gateway.queryProducts();
    _catalog = catalog;
    notifyListeners();
    return catalog;
  }

  /// Lance l'achat d'une formule. Le résultat (confirmé, en attente,
  /// annulé, erreur) arrive sur [events] et [entitlementStream] :
  /// cette méthode ne fait que lancer le flux natif Play.
  ///
  /// Lève [ProductNotFoundException] si la formule n'est pas proposée
  /// par le store, [PurchaseLaunchException] si Play refuse le flux.
  Future<void> buyPlan(PremiumPlan plan) async {
    final catalog = _catalog ?? await loadProducts();
    final offer = catalog.offerFor(plan);
    if (offer == null) {
      throw ProductNotFoundException(plan);
    }
    await buyOffer(offer);
  }

  /// Variante par identifiant texte (`monthly` / `annual` /
  /// `lifetime`), au format de `PaywallPage.onPurchase`.
  Future<void> buyPlanId(String planId) async {
    final plan = PremiumPlan.values.asNameMap()[planId];
    if (plan == null) {
      throw UnknownBillingException('plan inconnu: $planId');
    }
    await buyPlan(plan);
  }

  /// Lance l'achat d'une offre précise du catalogue.
  Future<void> buyOffer(PremiumOffer offer) async {
    final launched = await _gateway.buy(
      offer,
      applicationUserName: _applicationUserName,
    );
    if (!launched) {
      throw PurchaseLaunchException(
        'Play a refusé de lancer l\'achat ${offer.plan.name}',
      );
    }
  }

  /// Restaure les achats : réinterroge Play et réconcilie l'état.
  ///
  /// Sur Android, `queryPurchases` renvoie les achats possédés du
  /// compte Play de l'appareil (abonnement actif, lifetime) : c'est
  /// la restauration attendue après un changement d'appareil, sans
  /// compte applicatif. Si Play ne renvoie rien alors qu'un Premium
  /// était actif, l'état passe à
  /// [EntitlementStatus.expiredOrRevoked].
  Future<void> restore() async {
    await _reconcileOwnedPurchases(restored: true);
  }

  /// Réconcilie l'état avec les achats possédés selon Play.
  Future<void> _reconcileOwnedPurchases({bool restored = false}) async {
    final List<PurchaseDetails> owned;
    try {
      owned = await _gateway.queryOwnedPurchases();
    } on BillingException {
      rethrow;
    } on Object catch (error) {
      throw RestoreFailedException(
        'réinterrogation des achats possédés impossible',
        cause: error,
      );
    }
    await _enqueue(
      () => _handlePurchases(
        owned,
        reconcile: true,
        restored: restored,
      ),
    );
  }

  /// Sérialise le traitement des lots d'achats.
  Future<void> _enqueue(Future<void> Function() task) {
    final run = _processing.then((_) => task());
    // La chaîne ne doit jamais rester en erreur pour le lot suivant ;
    // l'erreur, elle, est propagée à l'appelant via [run].
    _processing = run.catchError((Object _) {});
    return run;
  }

  /// Traite un lot d'achats (flux, restauration ou réconciliation).
  ///
  /// En mode [reconcile], l'ensemble validé est reconstruit depuis ce
  /// lot : un abonnement expiré/révoqué, absent de la réponse Play,
  /// fait retomber le droit. Hors réconciliation, les achats validés
  /// s'ajoutent à l'ensemble connu.
  Future<void> _handlePurchases(
    List<PurchaseDetails> purchases, {
    bool reconcile = false,
    bool restored = false,
  }) async {
    if (reconcile) {
      _validated.clear();
      _pendingProductIds.clear();
    }
    for (final purchase in purchases) {
      await _handlePurchase(purchase, restored: restored);
    }
    _refreshEntitlement();
  }

  Future<void> _handlePurchase(
    PurchaseDetails purchase, {
    bool restored = false,
  }) async {
    final productId = purchase.productID;
    if (!NovaProducts.isKnownProduct(productId)) {
      // Produit inconnu de cette version : on finalise pour éviter
      // une redélivrance en boucle, sans accorder aucun droit.
      await _completeQuietly(purchase);
      return;
    }

    switch (purchase.status) {
      case PurchaseStatus.pending:
        // Paiement différé : aucun droit accordé, aucun acknowledge
        // (finaliser un achat pending lève une exception côté plugin).
        _pendingProductIds.add(productId);
        _refreshEntitlement();
        _emit(
          BillingEventKind.pending,
          productId: productId,
        );
      case PurchaseStatus.canceled:
        _pendingProductIds.remove(productId);
        _refreshEntitlement();
        _emit(
          BillingEventKind.canceled,
          productId: productId,
          error: const PurchaseCanceledException(),
        );
        await _completeQuietly(purchase);
      case PurchaseStatus.error:
        _pendingProductIds.remove(productId);
        _refreshEntitlement();
        _emitError(
          purchase.error == null
              ? const PurchaseFailedException('erreur d\'achat Play')
              : PurchaseFailedException.fromIapError(purchase.error!),
          productId: productId,
        );
        await _completeQuietly(purchase);
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        await _validateAndApply(
          purchase,
          restored: restored || purchase.status == PurchaseStatus.restored,
        );
    }
  }

  /// Valide un achat confirmé/restauré, applique le verdict, puis
  /// finalise (acknowledge) sauf si la validation est indisponible.
  Future<void> _validateAndApply(
    PurchaseDetails purchase, {
    required bool restored,
  }) async {
    final productId = purchase.productID;
    final candidate = PurchaseCandidate(
      productId: productId,
      purchaseToken: purchase.verificationData.serverVerificationData,
      purchaseId: purchase.purchaseID,
      localVerificationData: purchase.verificationData.localVerificationData,
      transactionDate: _parseTransactionDate(purchase.transactionDate),
    );

    final ValidationVerdict verdict;
    try {
      verdict = await _validator.validate(candidate);
    } on Object catch (error) {
      // Un validateur qui lève = validation indisponible : on ne
      // débloque rien et on ne finalise pas, l'achat sera représenté.
      _pendingProductIds.add(productId);
      _refreshEntitlement();
      _emitError(
        PurchaseValidationException(
          'validation impossible pour $productId : $error',
          code: ValidationVerdictKind.unavailable.name,
        ),
        productId: productId,
      );
      return;
    }

    switch (verdict.kind) {
      case ValidationVerdictKind.valid:
      case ValidationVerdictKind.expired:
      case ValidationVerdictKind.revoked:
        _pendingProductIds.remove(productId);
        _validated[productId] = ValidatedPurchase(
          productId: productId,
          verdict: verdict,
          source: _validator.source,
          validatedAt: _clock(),
          purchaseId: purchase.purchaseID,
          transactionDate: candidate.transactionDate,
        );
        _refreshEntitlement();
        _emit(
          restored ? BillingEventKind.restored : BillingEventKind.purchased,
          productId: productId,
          plan: _validated[productId]?.plan,
        );
        await _completeQuietly(purchase);
      case ValidationVerdictKind.pending:
        _pendingProductIds.add(productId);
        _refreshEntitlement();
        _emit(BillingEventKind.pending, productId: productId);
      case ValidationVerdictKind.invalid:
        // Achat rejeté : aucun droit. On finalise quand même pour
        // stopper la redélivrance en boucle d'un achat invalide.
        _pendingProductIds.remove(productId);
        _refreshEntitlement();
        _emitError(
          PurchaseValidationException(
            verdict.reason ?? 'achat rejeté par la validation',
            code: verdict.kind.name,
          ),
          productId: productId,
        );
        await _completeQuietly(purchase);
      case ValidationVerdictKind.unavailable:
        // Backend injoignable : droit non accordé, achat non finalisé,
        // il sera représenté au prochain lancement / restauration.
        _pendingProductIds.add(productId);
        _refreshEntitlement();
        _emitError(
          PurchaseValidationException(
            verdict.reason ?? 'validation momentanément indisponible',
            code: verdict.kind.name,
          ),
          productId: productId,
        );
    }
  }

  /// Acknowledge si le plugin le demande ; un échec est signalé en
  /// événement sans retirer un droit déjà validé (retenté au prochain
  /// lancement grâce à la redélivrance Play).
  Future<void> _completeQuietly(PurchaseDetails purchase) async {
    if (!purchase.pendingCompletePurchase) return;
    if (purchase.status == PurchaseStatus.pending) return;
    try {
      await _gateway.completePurchase(purchase);
    } on BillingException catch (error) {
      _emitError(error, productId: purchase.productID);
    } on Object catch (error) {
      _emitError(
        CompletePurchaseException(
          'acknowledge impossible pour ${purchase.productID}',
          cause: error,
        ),
        productId: purchase.productID,
      );
    }
  }

  /// Recalcule l'état depuis les achats validés et notifie si changé.
  void _refreshEntitlement() {
    final next = EntitlementState.derive(
      validated: _validated.values,
      pendingProductIds: _pendingProductIds,
      hadPremiumBefore: _hadPremiumThisSession,
      now: _clock(),
    );
    if (next.isPremium) _hadPremiumThisSession = true;
    if (next == _entitlement) return;
    _entitlement = next;
    if (!_disposed) {
      _entitlementController.add(next);
      notifyListeners();
    }
  }

  void _emit(
    BillingEventKind kind, {
    String? productId,
    PremiumPlan? plan,
    BillingException? error,
  }) {
    if (_disposed) return;
    _eventController.add(
      BillingEvent(
        kind: kind,
        entitlement: _entitlement,
        productId: productId,
        plan: plan,
        error: error,
      ),
    );
  }

  void _emitError(BillingException error, {String? productId}) {
    _emit(BillingEventKind.error, productId: productId, error: error);
  }

  DateTime? _parseTransactionDate(String? raw) {
    if (raw == null) return null;
    final millis = int.tryParse(raw);
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_purchaseSubscription?.cancel());
    unawaited(_entitlementController.close());
    unawaited(_eventController.close());
    super.dispose();
  }
}
