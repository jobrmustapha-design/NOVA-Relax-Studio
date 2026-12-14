import 'package:in_app_purchase/in_app_purchase.dart';

/// Catalogue des produits Google Play de NOVA Relax Studio.
///
/// Configuration imposée côté Play Console (à créer par Mustapha, aucun
/// code ne peut la créer) :
///
/// * abonnement `nova_premium` avec deux base plans : `monthly`
///   (renouvellement P1M) et `annual` (renouvellement P1Y) ;
/// * produit one-time **non consommable** `nova_premium_lifetime`.
///
/// Tarifs indicatifs de lancement : 4,99 €/mois, 29,99 €/an,
/// 49,99 € à vie. Ces montants ne doivent **jamais** être affichés tels
/// quels à l'utilisateur : le prix affiché est toujours
/// [PremiumOffer.displayPrice], c'est-à-dire `ProductDetails.price`
/// renvoyé par Google Play (localisé, taxes et devise du compte).
/// Les constantes [NovaProduct.indicativePriceEur] ne servent qu'à
/// documenter la grille visée et à repérer une erreur de configuration
/// dans la console.

/// Les trois formules Premium vendues dans l'app.
enum PremiumPlan {
  /// Abonnement mensuel : produit `nova_premium`, base plan `monthly`.
  monthly,

  /// Abonnement annuel : produit `nova_premium`, base plan `annual`.
  annual,

  /// Achat unique non consommable : produit `nova_premium_lifetime`.
  lifetime;

  /// Vrai pour les formules par abonnement (mensuel / annuel).
  bool get isSubscription => this != PremiumPlan.lifetime;
}

/// Nature d'un produit côté store.
enum NovaProductKind {
  /// Abonnement auto-renouvelable (base plans mensuel / annuel).
  subscription,

  /// Achat unique non consommable (jamais consommé, restaurable).
  oneTimeNonConsumable,
}

/// Définition statique d'une formule : identifiants store + tarif visé.
class NovaProduct {
  const NovaProduct({
    required this.plan,
    required this.productId,
    required this.kind,
    required this.indicativePriceEur,
    this.basePlanId,
  });

  /// Formule correspondante.
  final PremiumPlan plan;

  /// Identifiant du produit dans Google Play Console.
  final String productId;

  /// Nature du produit (abonnement ou one-time non consommable).
  final NovaProductKind kind;

  /// Tarif de lancement visé, en euros. **Indicatif uniquement** :
  /// ne jamais l'afficher, le prix réel vient du store.
  final double indicativePriceEur;

  /// Identifiant du base plan Play pour les abonnements, sinon `null`.
  final String? basePlanId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NovaProduct &&
          other.plan == plan &&
          other.productId == productId &&
          other.basePlanId == basePlanId;

  @override
  int get hashCode => Object.hash(plan, productId, basePlanId);

  @override
  String toString() => 'NovaProduct(${plan.name}, $productId'
      '${basePlanId == null ? '' : '/$basePlanId'})';
}

/// Identifiants et définitions des produits, source unique de vérité.
abstract final class NovaProducts {
  /// Produit d'abonnement Play (base plans `monthly` et `annual`).
  static const String subscriptionId = 'nova_premium';

  /// Produit one-time non consommable Play (accès à vie).
  static const String lifetimeId = 'nova_premium_lifetime';

  /// Base plan mensuel de [subscriptionId].
  static const String monthlyBasePlanId = 'monthly';

  /// Base plan annuel de [subscriptionId].
  static const String annualBasePlanId = 'annual';

  /// Formule mensuelle : 4,99 € indicatifs.
  static const NovaProduct monthly = NovaProduct(
    plan: PremiumPlan.monthly,
    productId: subscriptionId,
    kind: NovaProductKind.subscription,
    indicativePriceEur: 4.99,
    basePlanId: monthlyBasePlanId,
  );

  /// Formule annuelle : 29,99 € indicatifs.
  static const NovaProduct annual = NovaProduct(
    plan: PremiumPlan.annual,
    productId: subscriptionId,
    kind: NovaProductKind.subscription,
    indicativePriceEur: 29.99,
    basePlanId: annualBasePlanId,
  );

  /// Formule à vie : 49,99 € indicatifs.
  static const NovaProduct lifetime = NovaProduct(
    plan: PremiumPlan.lifetime,
    productId: lifetimeId,
    kind: NovaProductKind.oneTimeNonConsumable,
    indicativePriceEur: 49.99,
  );

  /// Les trois formules, dans l'ordre d'affichage du paywall.
  static const List<NovaProduct> catalog = <NovaProduct>[
    monthly,
    annual,
    lifetime,
  ];

  /// Identifiants à passer à `queryProductDetails`.
  static const Set<String> allIds = <String>{subscriptionId, lifetimeId};

  /// Définition d'une formule.
  static NovaProduct byPlan(PremiumPlan plan) => switch (plan) {
        PremiumPlan.monthly => monthly,
        PremiumPlan.annual => annual,
        PremiumPlan.lifetime => lifetime,
      };

  /// Formule associée à un base plan Play, ou `null` si inconnu.
  static PremiumPlan? planForBasePlanId(String? basePlanId) =>
      switch (basePlanId) {
        monthlyBasePlanId => PremiumPlan.monthly,
        annualBasePlanId => PremiumPlan.annual,
        _ => null,
      };

  /// Vrai si [productId] est un produit Premium connu de l'app.
  static bool isKnownProduct(String productId) => allIds.contains(productId);

  /// Vrai si [productId] est le produit d'abonnement.
  static bool isSubscriptionProduct(String productId) =>
      productId == subscriptionId;

  /// Vrai si [productId] est le produit à vie.
  static bool isLifetimeProduct(String productId) => productId == lifetimeId;
}

/// Une offre réellement achetable, telle que renvoyée par le store.
///
/// Enveloppe un [ProductDetails] du plugin `in_app_purchase` et y ajoute
/// la formule NOVA correspondante. Sur Android, un même produit
/// d'abonnement donne **un [ProductDetails] par offre**
/// (`subscriptionOfferDetails`) : le gateway choisit l'offre du base
/// plan `monthly` resp. `annual` et conserve son `offerToken`, sans
/// lequel Play refuse de lancer le flux d'achat d'un abonnement.
class PremiumOffer {
  const PremiumOffer({
    required this.plan,
    required this.details,
    this.basePlanId,
    this.offerId,
    this.offerToken,
    this.billingPeriod,
    this.recurringDisplayPrice,
    this.hasIntroductoryPhase = false,
  });

  /// Formule NOVA de cette offre.
  final PremiumPlan plan;

  /// Détails store bruts (titre, description, prix localisé…).
  final ProductDetails details;

  /// Base plan Play (`monthly` / `annual`), `null` pour le lifetime
  /// ou quand la plateforme ne l'expose pas.
  final String? basePlanId;

  /// Identifiant d'offre promotionnelle Play, `null` pour l'offre de
  /// base du base plan (cas normal sans promotion).
  final String? offerId;

  /// Jeton d'offre à passer à Play pour acheter cette offre précise.
  /// `null` pour le produit one-time (Play l'interdit dans ce cas).
  final String? offerToken;

  /// Période de facturation ISO 8601 de la phase récurrente
  /// (`P1M`, `P1Y`…), `null` pour le lifetime ou si inconnue.
  final String? billingPeriod;

  /// Prix localisé de la phase récurrente quand [displayPrice] est
  /// celui d'une phase d'introduction (essai / prix promo), sinon
  /// `null` : dans ce cas [displayPrice] est déjà le prix récurrent.
  final String? recurringDisplayPrice;

  /// Vrai si la première phase de prix est une phase d'introduction
  /// (essai gratuit ou prix réduit temporaire). L'UI doit alors
  /// afficher aussi [recurringDisplayPrice] pour rester honnête.
  final bool hasIntroductoryPhase;

  /// Identifiant store du produit (`nova_premium`…).
  String get productId => details.id;

  /// **Le prix à afficher** : `ProductDetails.price`, formaté et
  /// localisé par Google Play. Ne jamais afficher un prix codé en dur.
  String get displayPrice => details.price;

  /// Prix numérique brut dans [currencyCode] (comparaisons, tri).
  double get rawPrice => details.rawPrice;

  /// Code devise ISO 4217 du prix (ex. `EUR`).
  String get currencyCode => details.currencyCode;

  /// Titre localisé du produit côté store.
  String get title => details.title;

  /// Description localisée du produit côté store.
  String get description => details.description;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PremiumOffer &&
          other.plan == plan &&
          other.productId == productId &&
          other.basePlanId == basePlanId &&
          other.offerId == offerId &&
          other.offerToken == offerToken;

  @override
  int get hashCode =>
      Object.hash(plan, productId, basePlanId, offerId, offerToken);

  @override
  String toString() => 'PremiumOffer(${plan.name}, $productId'
      '${basePlanId == null ? '' : '/$basePlanId'}, $displayPrice)';
}

/// Résultat d'une interrogation du catalogue store.
///
/// [offers] ne contient que les formules effectivement trouvées et
/// achetable ; [notFoundIds] liste les identifiants que Play n'a pas
/// reconnus (produit pas encore créé/activé dans la console, pays non
/// couvert…). Une formule absente doit être désactivée dans l'UI,
/// jamais vendue à un prix inventé.
class ProductCatalog {
  const ProductCatalog({
    required this.offers,
    this.notFoundIds = const <String>[],
  });

  /// Catalogue vide (store injoignable ou rien de configuré).
  static const ProductCatalog empty = ProductCatalog(offers: <PremiumOffer>[]);

  /// Offres achetable, au plus une par [PremiumPlan].
  final List<PremiumOffer> offers;

  /// Identifiants demandés mais inconnus du store.
  final List<String> notFoundIds;

  /// Offre d'une formule, ou `null` si le store ne la propose pas.
  PremiumOffer? offerFor(PremiumPlan plan) {
    for (final offer in offers) {
      if (offer.plan == plan) return offer;
    }
    return null;
  }

  /// Offre mensuelle, si disponible.
  PremiumOffer? get monthly => offerFor(PremiumPlan.monthly);

  /// Offre annuelle, si disponible.
  PremiumOffer? get annual => offerFor(PremiumPlan.annual);

  /// Offre à vie, si disponible.
  PremiumOffer? get lifetime => offerFor(PremiumPlan.lifetime);

  /// Vrai si les trois formules sont achetable.
  bool get isComplete =>
      PremiumPlan.values.every((plan) => offerFor(plan) != null);

  /// Vrai si aucune formule n'est achetable.
  bool get isEmpty => offers.isEmpty;

  /// Prix localisés par nom de plan (`monthly` / `annual` / `lifetime`),
  /// au format attendu par `PaywallPage.storePrices`.
  Map<String, String> get storePrices => <String, String>{
        for (final offer in offers) offer.plan.name: offer.displayPrice,
      };

  @override
  String toString() =>
      'ProductCatalog(${offers.join(', ')}; notFound: $notFoundIds)';
}
