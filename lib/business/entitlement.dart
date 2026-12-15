import 'dart:convert';

import 'premium_features.dart';
import 'products.dart';

/// Droit d'accès Premium dérivé des achats **validés**.
///
/// Règle d'or : aucun booléen local persisté ne fait foi. L'état
/// Premium est recalculé à chaque lancement à partir des achats que
/// Google Play déclare possédés (`queryPurchases` / restauration) et
/// que le [PurchaseValidator] a acceptés. Si Play ne renvoie plus
/// l'abonnement (expiré, remboursé, révoqué), le droit retombe.
///
/// ## Vérification locale : provisoire, en attendant un backend
///
/// [LocalProvisionalValidator] ne fait que des contrôles de cohérence
/// sur l'appareil (produit connu, jeton présent, JSON d'achat Play
/// lisible et à l'état « purchased »). Il ne prouve **pas**
/// l'authenticité cryptographique de l'achat : un appareil rooté peut
/// le contourner, et il ignore remboursements/révocations survenus
/// après l'achat tant que Play n'est pas réinterrogé.
///
/// La voie cible est un backend qui appelle l'API Google Play
/// Developer (`purchases.subscriptionsv2.get` /
/// `purchases.products.get`) avec le `purchaseToken`, suit les
/// Real-time Developer Notifications (renouvellement, annulation,
/// remboursement, révocation) et renvoie un [ValidationVerdict]
/// daté (expiration, auto-renouvellement). Brancher ce backend =
/// fournir un autre [PurchaseValidator] au `BillingService`, sans
/// changer l'UI ni [EntitlementState].

/// Configuration du déblocage unique « 12 expériences + zéro pub ».
///
/// Préparé le 15/12/2026, **non vendu** : aucun produit Play réel
/// n'existe, aucun prix n'est approuvé, rien n'est affiché dans le
/// paywall. Tant que [productId] vaut `null` (défaut), aucun achat
/// ne peut fonder ce niveau. Le jour où Mustapha décide, il suffira
/// de créer le produit one-time dans Play Console et de renseigner
/// son identifiant ici (et de l'ajouter au catalogue interrogé) :
/// l'entitlement, le gating et le zéro-pub suivront sans autre code.
abstract final class ExperiencesUnlockConfig {
  /// Identifiant Play du futur produit one-time, `null` = pas encore
  /// décidé/créé, niveau inactif et invendable.
  static const String? productId = null;

  /// Vrai seulement quand un produit réel est configuré.
  static bool get isConfigured => productId != null;
}

/// Statut du droit d'accès de l'utilisateur.
enum EntitlementStatus {
  /// Aucun achat valide : accès gratuit.
  free,

  /// Abonnement `nova_premium` actif (mensuel ou annuel).
  premiumSubscription,

  /// Achat à vie `nova_premium_lifetime` valide.
  premiumLifetime,

  /// Déblocage unique valide (12 expériences + zéro pub, sans les
  /// thèmes/ambiances/programmes). Inatteignable tant que
  /// [ExperiencesUnlockConfig.productId] est `null`.
  experiencesUnlock,

  /// Achat en attente de paiement (ex. paiement différé Play) ou de
  /// validation serveur : **pas encore Premium**, ne pas débloquer.
  pending,

  /// Un achat existait mais il est expiré, remboursé ou révoqué.
  expiredOrRevoked,
}

/// Origine de la validation d'un achat.
enum ValidationSource {
  /// Contrôles locaux provisoires (voir [LocalProvisionalValidator]).
  localProvisional,

  /// Validation par le backend via l'API Google Play Developer.
  server,
}

/// Un achat candidat à validation, extrait d'un `PurchaseDetails`.
///
/// [purchaseToken] est le secret à transmettre au backend
/// (`serverVerificationData` du plugin) ; il ne doit jamais être
/// journalisé ni affiché — [toString] le masque volontairement.
class PurchaseCandidate {
  const PurchaseCandidate({
    required this.productId,
    required this.purchaseToken,
    this.purchaseId,
    this.localVerificationData,
    this.transactionDate,
    this.basePlanId,
  });

  /// Produit acheté (`nova_premium` / `nova_premium_lifetime`).
  final String productId;

  /// Jeton d'achat Play, à vérifier côté serveur.
  final String purchaseToken;

  /// Identifiant de commande Play, si fourni.
  final String? purchaseId;

  /// JSON d'achat Play (`originalJson`), pour contrôle local.
  final String? localVerificationData;

  /// Date de transaction (millisecondes epoch), si fournie.
  final DateTime? transactionDate;

  /// Base plan acheté si connu (`monthly` / `annual`).
  ///
  /// Play ne le renvoie pas dans l'achat : en local il reste `null`
  /// (la formule exacte d'un abonnement actif est alors inconnue,
  /// seul le statut Premium compte) ; le backend peut le déterminer
  /// via `subscriptionsv2` et le renvoyer dans le verdict.
  final String? basePlanId;

  @override
  String toString() => 'PurchaseCandidate($productId, '
      'purchaseId: $purchaseId, token: <masqué>)';
}

/// Issue d'une validation d'achat.
enum ValidationVerdictKind {
  /// Achat authentique et droit actif.
  valid,

  /// Achat authentique mais abonnement expiré.
  expired,

  /// Achat remboursé / révoqué par Play ou le support.
  revoked,

  /// Achat rejeté (produit inconnu, jeton absent, état incohérent,
  /// signature invalide côté serveur…).
  invalid,

  /// Validation impossible pour l'instant (backend injoignable).
  /// Le droit n'est pas accordé et l'achat n'est pas finalisé :
  /// il sera représenté au prochain lancement.
  unavailable,

  /// Paiement encore en attente côté Play.
  pending,
}

/// Verdict d'un [PurchaseValidator] pour un [PurchaseCandidate].
class ValidationVerdict {
  const ValidationVerdict(
    this.kind, {
    this.expiryDate,
    this.autoRenewing,
    this.basePlanId,
    this.reason,
  });

  /// Achat valide ; [expiryDate] / [autoRenewing] si connus.
  const ValidationVerdict.valid({
    DateTime? expiryDate,
    bool? autoRenewing,
    String? basePlanId,
  }) : this(
          ValidationVerdictKind.valid,
          expiryDate: expiryDate,
          autoRenewing: autoRenewing,
          basePlanId: basePlanId,
        );

  /// Abonnement expiré à [expiryDate] si connue.
  const ValidationVerdict.expired({DateTime? expiryDate, String? reason})
      : this(
          ValidationVerdictKind.expired,
          expiryDate: expiryDate,
          reason: reason,
        );

  /// Achat révoqué / remboursé.
  const ValidationVerdict.revoked({String? reason})
      : this(ValidationVerdictKind.revoked, reason: reason);

  /// Achat rejeté, avec [reason] technique (jamais affichée telle quelle).
  const ValidationVerdict.invalid(String reason)
      : this(ValidationVerdictKind.invalid, reason: reason);

  /// Validation momentanément impossible.
  const ValidationVerdict.unavailable({String? reason})
      : this(ValidationVerdictKind.unavailable, reason: reason);

  /// Paiement en attente.
  const ValidationVerdict.pending() : this(ValidationVerdictKind.pending);

  /// Issue de la validation.
  final ValidationVerdictKind kind;

  /// Fin de la période payée (abonnements), si le validateur la connaît.
  final DateTime? expiryDate;

  /// Auto-renouvellement actif, si connu.
  final bool? autoRenewing;

  /// Base plan confirmé (`monthly` / `annual`), si connu.
  final String? basePlanId;

  /// Raison technique d'un rejet, pour journalisation interne.
  final String? reason;

  /// Vrai si le droit doit être accordé.
  bool get isValid => kind == ValidationVerdictKind.valid;

  @override
  String toString() => 'ValidationVerdict(${kind.name}'
      '${expiryDate == null ? '' : ', expiry: $expiryDate'}'
      '${reason == null ? '' : ', reason: $reason'})';
}

/// Point d'extension de validation des achats.
///
/// Implémentation actuelle : [LocalProvisionalValidator] (provisoire).
/// Implémentation cible : un validateur qui envoie
/// [PurchaseCandidate.purchaseToken] au backend, lequel interroge
/// l'API Google Play Developer et renvoie l'expiration réelle.
abstract interface class PurchaseValidator {
  /// Valide un achat candidat et renvoie le verdict.
  Future<ValidationVerdict> validate(PurchaseCandidate candidate);

  /// Origine des verdicts produits par ce validateur.
  ValidationSource get source;
}

/// Validation locale **provisoire**, sans backend.
///
/// Contrôles effectués : produit connu, jeton non vide, et si le JSON
/// d'achat Play est présent et lisible : `productId` cohérent et
/// `purchaseState == 1` (purchased ; `2` = pending). Aucune
/// vérification de signature : ce validateur fait confiance à ce que
/// le BillingClient de l'appareil rapporte. C'est le comportement
/// standard d'une v1 sans serveur, mais il doit être remplacé par une
/// validation serveur avant de considérer le Premium comme protégé
/// (voir la documentation en tête de fichier).
class LocalProvisionalValidator implements PurchaseValidator {
  const LocalProvisionalValidator();

  @override
  ValidationSource get source => ValidationSource.localProvisional;

  @override
  Future<ValidationVerdict> validate(PurchaseCandidate candidate) async {
    if (!NovaProducts.isKnownProduct(candidate.productId)) {
      return ValidationVerdict.invalid(
        'produit inconnu: ${candidate.productId}',
      );
    }
    if (candidate.purchaseToken.trim().isEmpty) {
      return const ValidationVerdict.invalid('jeton d\'achat absent');
    }

    final rawJson = candidate.localVerificationData;
    if (rawJson != null && rawJson.trim().isNotEmpty) {
      Object? decoded;
      try {
        decoded = jsonDecode(rawJson);
      } on FormatException {
        // JSON illisible : on ne bloque pas un achat que Play déclare
        // possédé, la validation locale étant de toute façon
        // provisoire. Le backend, lui, rejettera ce cas.
        decoded = null;
      }
      if (decoded is Map<String, Object?>) {
        final jsonProductId = decoded['productId'];
        if (jsonProductId is String &&
            jsonProductId.isNotEmpty &&
            jsonProductId != candidate.productId) {
          return const ValidationVerdict.invalid(
            'productId du JSON incohérent avec l\'achat',
          );
        }
        // purchaseState Play : 0 = non spécifié, 1 = purchased,
        // 2 = pending (paiement différé).
        final purchaseState = decoded['purchaseState'];
        if (purchaseState == 2) {
          return const ValidationVerdict.pending();
        }
        if (purchaseState is int && purchaseState != 0 && purchaseState != 1) {
          return ValidationVerdict.invalid(
            'purchaseState inattendu: $purchaseState',
          );
        }
        final autoRenewing = decoded['autoRenewing'];
        return ValidationVerdict.valid(
          autoRenewing: autoRenewing is bool ? autoRenewing : null,
          basePlanId: candidate.basePlanId,
        );
      }
    }
    return ValidationVerdict.valid(basePlanId: candidate.basePlanId);
  }
}

/// Un achat ayant passé la validation, avec son verdict daté.
class ValidatedPurchase {
  const ValidatedPurchase({
    required this.productId,
    required this.verdict,
    required this.source,
    required this.validatedAt,
    this.purchaseId,
    this.transactionDate,
  });

  /// Produit acheté.
  final String productId;

  /// Verdict obtenu (valide, expiré ou révoqué).
  final ValidationVerdict verdict;

  /// Origine de la validation (locale provisoire ou serveur).
  final ValidationSource source;

  /// Instant de la validation.
  final DateTime validatedAt;

  /// Identifiant de commande Play, si fourni.
  final String? purchaseId;

  /// Date de transaction, si fournie.
  final DateTime? transactionDate;

  /// Formule déduite : lifetime, ou base plan confirmé par le
  /// validateur, sinon `null` (abonnement actif de formule inconnue
  /// en validation locale).
  PremiumPlan? get plan {
    if (NovaProducts.isLifetimeProduct(productId)) {
      return PremiumPlan.lifetime;
    }
    return NovaProducts.planForBasePlanId(verdict.basePlanId);
  }

  /// Vrai si ce droit est actif à l'instant [now] : verdict valide et
  /// expiration (si connue) encore dans le futur. Un verdict valide
  /// sans date d'expiration vaut actif : c'est Play, réinterrogé à
  /// chaque lancement, qui cessera de renvoyer l'achat expiré.
  bool isActiveAt(DateTime now) {
    if (!verdict.isValid) return false;
    final expiry = verdict.expiryDate;
    return expiry == null || expiry.isAfter(now);
  }

  /// Vrai si l'achat est connu mais terminé (expiré ou révoqué),
  /// y compris verdict valide dont l'expiration est déjà passée.
  bool isEndedAt(DateTime now) =>
      verdict.kind == ValidationVerdictKind.expired ||
      verdict.kind == ValidationVerdictKind.revoked ||
      (verdict.isValid &&
          verdict.expiryDate != null &&
          !verdict.expiryDate!.isAfter(now));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ValidatedPurchase &&
          other.productId == productId &&
          other.purchaseId == purchaseId &&
          other.verdict.kind == verdict.kind &&
          other.verdict.expiryDate == verdict.expiryDate &&
          other.verdict.basePlanId == verdict.basePlanId;

  @override
  int get hashCode => Object.hash(
        productId,
        purchaseId,
        verdict.kind,
        verdict.expiryDate,
        verdict.basePlanId,
      );

  @override
  String toString() => 'ValidatedPurchase($productId, ${verdict.kind.name}, '
      'source: ${source.name})';
}

/// État du droit Premium, dérivé des achats validés.
///
/// Immuable ; reconstruit par [EntitlementState.derive] à chaque
/// changement (achat, restauration, expiration détectée…). L'UI ne
/// lit que [status] / [isPremium] : jamais un booléen persisté.
class EntitlementState {
  const EntitlementState({
    required this.status,
    this.activePurchase,
    this.pendingProductId,
    required this.updatedAt,
  });

  /// État initial avant toute interrogation du store : gratuit.
  factory EntitlementState.free({DateTime? at}) => EntitlementState(
        status: EntitlementStatus.free,
        updatedAt: at ?? DateTime.fromMillisecondsSinceEpoch(0),
      );

  /// Dérive l'état depuis les achats validés et les achats en attente.
  ///
  /// Priorité : lifetime actif > abonnement actif > déblocage unique >
  /// achat en attente >
  /// expiré/révoqué > gratuit. [hadPremiumBefore] sert uniquement à
  /// étiqueter « expiré » plutôt que « gratuit » quand Play ne renvoie
  /// plus aucun achat alors que la session en avait un actif ; ce
  /// n'est pas une preuve de droit et il n'est jamais persisté.
  factory EntitlementState.derive({
    required Iterable<ValidatedPurchase> validated,
    Set<String> pendingProductIds = const <String>{},
    bool hadPremiumBefore = false,
    String? unlockProductId = ExperiencesUnlockConfig.productId,
    required DateTime now,
  }) {
    ValidatedPurchase? lifetime;
    ValidatedPurchase? subscription;
    ValidatedPurchase? unlock;
    var sawEnded = false;
    for (final purchase in validated) {
      if (purchase.isActiveAt(now)) {
        if (NovaProducts.isLifetimeProduct(purchase.productId)) {
          lifetime ??= purchase;
        } else if (NovaProducts.isSubscriptionProduct(purchase.productId)) {
          subscription ??= purchase;
        } else if (unlockProductId != null &&
            purchase.productId == unlockProductId) {
          unlock ??= purchase;
        }
      } else if (purchase.isEndedAt(now)) {
        sawEnded = true;
      }
    }
    if (lifetime != null) {
      return EntitlementState(
        status: EntitlementStatus.premiumLifetime,
        activePurchase: lifetime,
        pendingProductId: _firstPending(pendingProductIds),
        updatedAt: now,
      );
    }
    if (subscription != null) {
      return EntitlementState(
        status: EntitlementStatus.premiumSubscription,
        activePurchase: subscription,
        pendingProductId: _firstPending(pendingProductIds),
        updatedAt: now,
      );
    }
    if (unlock != null) {
      return EntitlementState(
        status: EntitlementStatus.experiencesUnlock,
        activePurchase: unlock,
        pendingProductId: _firstPending(pendingProductIds),
        updatedAt: now,
      );
    }
    final pending = _firstPending(pendingProductIds);
    if (pending != null) {
      return EntitlementState(
        status: EntitlementStatus.pending,
        pendingProductId: pending,
        updatedAt: now,
      );
    }
    if (sawEnded || hadPremiumBefore) {
      return EntitlementState(
        status: EntitlementStatus.expiredOrRevoked,
        updatedAt: now,
      );
    }
    return EntitlementState(
      status: EntitlementStatus.free,
      updatedAt: now,
    );
  }

  static String? _firstPending(Set<String> pendingProductIds) =>
      pendingProductIds.isEmpty ? null : pendingProductIds.first;

  /// Statut courant du droit.
  final EntitlementStatus status;

  /// Achat actif qui fonde le droit, si Premium.
  final ValidatedPurchase? activePurchase;

  /// Produit dont l'achat est en attente, si [status] est
  /// [EntitlementStatus.pending] (ou en plus d'un droit actif).
  final String? pendingProductId;

  /// Instant du dernier recalcul.
  final DateTime updatedAt;

  /// Vrai si le Premium doit être débloqué **maintenant**.
  ///
  /// Faux en [EntitlementStatus.pending] : un paiement différé ne
  /// débloque rien tant que Play ne confirme pas l'achat.
  bool get isPremium =>
      status == EntitlementStatus.premiumSubscription ||
      status == EntitlementStatus.premiumLifetime;

  /// Niveau d'accès durable dérivé du statut (voir
  /// `premium_features.dart`) : Premium, déblocage unique préparé,
  /// ou gratuit. L'aperçu rewarded n'y figure pas : il est
  /// temporaire et propre à une expérience.
  NovaAccessTier get tier => switch (status) {
        EntitlementStatus.premiumSubscription ||
        EntitlementStatus.premiumLifetime =>
          NovaAccessTier.premium,
        EntitlementStatus.experiencesUnlock => NovaAccessTier.experiencesUnlock,
        EntitlementStatus.free ||
        EntitlementStatus.pending ||
        EntitlementStatus.expiredOrRevoked =>
          NovaAccessTier.free,
      };

  /// Zéro publicité (Premium ou déblocage unique).
  bool get isAdsFree => tier != NovaAccessTier.free;

  /// Vrai si un achat est en attente de paiement ou de validation.
  bool get isPending => status == EntitlementStatus.pending;

  /// Formule active si elle est connue (toujours pour le lifetime ;
  /// pour un abonnement, seulement si le validateur serveur a
  /// confirmé le base plan).
  PremiumPlan? get activePlan => activePurchase?.plan;

  /// Fin de période payée si connue (validation serveur).
  DateTime? get expiryDate => activePurchase?.verdict.expiryDate;

  /// Auto-renouvellement si connu.
  bool? get autoRenewing => activePurchase?.verdict.autoRenewing;

  /// Origine de la validation du droit actif (locale provisoire ou
  /// serveur), `null` si non Premium.
  ValidationSource? get validationSource => activePurchase?.source;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EntitlementState &&
          other.status == status &&
          other.activePurchase == activePurchase &&
          other.pendingProductId == pendingProductId;

  @override
  int get hashCode => Object.hash(status, activePurchase, pendingProductId);

  @override
  String toString() => 'EntitlementState(${status.name}'
      '${activePurchase == null ? '' : ', $activePurchase'}'
      '${pendingProductId == null ? '' : ', pending: $pendingProductId'})';
}
