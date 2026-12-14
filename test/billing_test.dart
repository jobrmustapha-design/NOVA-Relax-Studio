import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:nova_relax_studio/business/billing_service.dart';
import 'package:nova_relax_studio/business/entitlement.dart';
import 'package:nova_relax_studio/business/products.dart';

/// Faux gateway : aucun appel Google Play, tout est piloté par le test.
class FakeBillingGateway implements BillingGateway {
  final StreamController<List<PurchaseDetails>> _controller =
      StreamController<List<PurchaseDetails>>.broadcast();

  bool available = true;
  ProductCatalog catalog = fakeCatalog();
  List<PurchaseDetails> owned = <PurchaseDetails>[];
  bool buyResult = true;
  Object? queryOwnedError;
  Object? completeError;

  final List<PremiumOffer> buyCalls = <PremiumOffer>[];
  final List<String?> buyApplicationUserNames = <String?>[];
  final List<PurchaseDetails> completed = <PurchaseDetails>[];
  int restoreCalls = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _controller.stream;

  void emit(List<PurchaseDetails> purchases) => _controller.add(purchases);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductCatalog> queryProducts() async => catalog;

  @override
  Future<bool> buy(
    PremiumOffer offer, {
    String? applicationUserName,
  }) async {
    buyCalls.add(offer);
    buyApplicationUserNames.add(applicationUserName);
    return buyResult;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalls++;
    emit(owned);
  }

  @override
  Future<List<PurchaseDetails>> queryOwnedPurchases() async {
    final error = queryOwnedError;
    if (error != null) throw error;
    return owned;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    final error = completeError;
    if (error != null) throw error;
    completed.add(purchase);
  }

  Future<void> close() => _controller.close();
}

/// Faux validateur « serveur » : verdicts pilotés par produit.
class FakeServerValidator implements PurchaseValidator {
  FakeServerValidator(this.verdicts);

  final Map<String, ValidationVerdict> verdicts;

  @override
  ValidationSource get source => ValidationSource.server;

  @override
  Future<ValidationVerdict> validate(PurchaseCandidate candidate) async =>
      verdicts[candidate.productId] ?? const ValidationVerdict.valid();
}

ProductDetails fakeDetails(String id, String price, double rawPrice) {
  return ProductDetails(
    id: id,
    title: 'NOVA Premium',
    description: 'Premium',
    price: price,
    rawPrice: rawPrice,
    currencyCode: 'EUR',
    currencySymbol: '€',
  );
}

/// Catalogue store fictif. Le prix mensuel (5,49 €) diffère
/// volontairement du tarif indicatif (4,99 €) : c'est le prix store
/// qui doit être affiché.
ProductCatalog fakeCatalog() {
  return ProductCatalog(
    offers: <PremiumOffer>[
      PremiumOffer(
        plan: PremiumPlan.monthly,
        details: fakeDetails(NovaProducts.subscriptionId, '5,49 €', 5.49),
        basePlanId: NovaProducts.monthlyBasePlanId,
        offerToken: 'token-monthly',
        billingPeriod: 'P1M',
      ),
      PremiumOffer(
        plan: PremiumPlan.annual,
        details: fakeDetails(NovaProducts.subscriptionId, '29,99 €', 29.99),
        basePlanId: NovaProducts.annualBasePlanId,
        offerToken: 'token-annual',
        billingPeriod: 'P1Y',
      ),
      PremiumOffer(
        plan: PremiumPlan.lifetime,
        details: fakeDetails(NovaProducts.lifetimeId, '49,99 €', 49.99),
      ),
    ],
  );
}

PurchaseDetails fakePurchase({
  String productId = NovaProducts.subscriptionId,
  PurchaseStatus status = PurchaseStatus.purchased,
  String token = 'purchase-token-123',
  bool pendingCompletePurchase = true,
  IAPError? error,
  String? localJson,
}) {
  final purchase = PurchaseDetails(
    purchaseID: 'GPA.1234-5678',
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: localJson ??
          jsonEncode(<String, Object?>{
            'productId': productId,
            'purchaseState': 1,
            'autoRenewing': true,
          }),
      serverVerificationData: token,
      source: 'google_play',
    ),
    transactionDate: '1765600000000',
    status: status,
  );
  purchase.pendingCompletePurchase = pendingCompletePurchase;
  purchase.error = error;
  return purchase;
}

final DateTime kNow = DateTime(2026, 12, 14, 12);

Future<void> flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeBillingGateway gateway;
  late List<BillingEvent> events;
  BillingService? service;

  BillingService makeService({PurchaseValidator? validator}) {
    final created = BillingService(
      gateway: gateway,
      validator: validator ?? const LocalProvisionalValidator(),
      applicationUserName: 'hashed-account-id',
      clock: () => kNow,
    );
    created.events.listen(events.add);
    service = created;
    return created;
  }

  setUp(() {
    gateway = FakeBillingGateway();
    events = <BillingEvent>[];
    service = null;
  });

  tearDown(() async {
    service?.dispose();
    await gateway.close();
  });

  group('catalogue produits', () {
    test('identifiants et base plans imposés', () {
      expect(NovaProducts.subscriptionId, 'nova_premium');
      expect(NovaProducts.lifetimeId, 'nova_premium_lifetime');
      expect(NovaProducts.monthly.basePlanId, 'monthly');
      expect(NovaProducts.annual.basePlanId, 'annual');
      expect(NovaProducts.lifetime.basePlanId, isNull);
      expect(
        NovaProducts.allIds,
        <String>{'nova_premium', 'nova_premium_lifetime'},
      );
      expect(NovaProducts.monthly.indicativePriceEur, 4.99);
      expect(NovaProducts.annual.indicativePriceEur, 29.99);
      expect(NovaProducts.lifetime.indicativePriceEur, 49.99);
    });

    test('le prix affiché vient du store, pas du tarif indicatif', () {
      final catalog = fakeCatalog();
      expect(catalog.isComplete, isTrue);
      expect(catalog.monthly!.displayPrice, '5,49 €');
      expect(catalog.storePrices, <String, String>{
        'monthly': '5,49 €',
        'annual': '29,99 €',
        'lifetime': '49,99 €',
      });
    });
  });

  group('initialisation et droit actif', () {
    test('sans achat possédé : gratuit, catalogue chargé', () async {
      final billing = makeService();
      await billing.initialize();

      expect(billing.storeAvailable, isTrue);
      expect(billing.catalog!.isComplete, isTrue);
      expect(billing.entitlement.status, EntitlementStatus.free);
      expect(billing.entitlement.isPremium, isFalse);
    });

    test(
        'abonnement possédé au lancement : premiumSubscription, '
        'acknowledge effectué', () async {
      gateway.owned = <PurchaseDetails>[fakePurchase()];
      final billing = makeService();
      await billing.initialize();

      expect(
        billing.entitlement.status,
        EntitlementStatus.premiumSubscription,
      );
      expect(billing.entitlement.isPremium, isTrue);
      expect(
        billing.entitlement.validationSource,
        ValidationSource.localProvisional,
      );
      expect(gateway.completed, hasLength(1));
    });

    test('lifetime possédé : premiumLifetime, formule connue', () async {
      gateway.owned = <PurchaseDetails>[
        fakePurchase(productId: NovaProducts.lifetimeId),
      ];
      final billing = makeService();
      await billing.initialize();

      expect(billing.entitlement.status, EntitlementStatus.premiumLifetime);
      expect(billing.entitlement.activePlan, PremiumPlan.lifetime);
      expect(billing.entitlement.isPremium, isTrue);
    });

    test('store indisponible : erreur typée, reste gratuit', () async {
      gateway.available = false;
      final billing = makeService();

      await expectLater(
        billing.initialize(),
        throwsA(isA<BillingUnavailableException>()),
      );
      expect(billing.entitlement.status, EntitlementStatus.free);
    });
  });

  group('flux d\'achat', () {
    test('buyPlan lance l\'offre du bon base plan avec offerToken', () async {
      final billing = makeService();
      await billing.initialize();
      await billing.buyPlan(PremiumPlan.annual);

      expect(gateway.buyCalls, hasLength(1));
      expect(gateway.buyCalls.single.plan, PremiumPlan.annual);
      expect(gateway.buyCalls.single.offerToken, 'token-annual');
      expect(gateway.buyApplicationUserNames.single, 'hashed-account-id');
    });

    test('buyPlanId accepte les identifiants du paywall', () async {
      final billing = makeService();
      await billing.initialize();
      await billing.buyPlanId('monthly');

      expect(gateway.buyCalls.single.plan, PremiumPlan.monthly);
      await expectLater(
        billing.buyPlanId('weekly'),
        throwsA(isA<UnknownBillingException>()),
      );
    });

    test('formule absente du store : ProductNotFoundException', () async {
      gateway.catalog = ProductCatalog(
        offers: <PremiumOffer>[fakeCatalog().monthly!],
        notFoundIds: const <String>[NovaProducts.lifetimeId],
      );
      final billing = makeService();
      await billing.initialize();

      await expectLater(
        billing.buyPlan(PremiumPlan.lifetime),
        throwsA(isA<ProductNotFoundException>()),
      );
    });

    test('flux refusé par Play : PurchaseLaunchException', () async {
      gateway.buyResult = false;
      final billing = makeService();
      await billing.initialize();

      await expectLater(
        billing.buyPlan(PremiumPlan.monthly),
        throwsA(isA<PurchaseLaunchException>()),
      );
    });

    test('achat confirmé sur le flux : Premium + acknowledge', () async {
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[fakePurchase()]);
      await flush();

      expect(
        billing.entitlement.status,
        EntitlementStatus.premiumSubscription,
      );
      expect(gateway.completed, hasLength(1));
      expect(events.last.kind, BillingEventKind.purchased);
    });

    test(
        'annulation : événement canceled, aucun droit, pas d\'erreur '
        'alarmante', () async {
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[
        fakePurchase(status: PurchaseStatus.canceled),
      ]);
      await flush();

      expect(billing.entitlement.status, EntitlementStatus.free);
      expect(events.last.kind, BillingEventKind.canceled);
      expect(events.last.error, isA<PurchaseCanceledException>());
    });

    test('erreur Play sur le flux : événement error typé', () async {
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[
        fakePurchase(
          status: PurchaseStatus.error,
          error: IAPError(
            source: 'google_play',
            code: 'billing_unavailable',
            message: 'Billing unavailable',
          ),
        ),
      ]);
      await flush();

      expect(billing.entitlement.isPremium, isFalse);
      expect(events.last.kind, BillingEventKind.error);
      final error = events.last.error;
      expect(error, isA<PurchaseFailedException>());
      expect(error!.code, 'billing_unavailable');
    });
  });

  group('pending', () {
    test(
        'paiement différé : pending, pas Premium, pas d\'acknowledge ; '
        'puis confirmation', () async {
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[
        fakePurchase(status: PurchaseStatus.pending),
      ]);
      await flush();

      expect(billing.entitlement.status, EntitlementStatus.pending);
      expect(billing.entitlement.isPremium, isFalse);
      expect(billing.entitlement.pendingProductId, NovaProducts.subscriptionId);
      expect(gateway.completed, isEmpty);
      expect(events.last.kind, BillingEventKind.pending);

      gateway.emit(<PurchaseDetails>[fakePurchase()]);
      await flush();

      expect(
        billing.entitlement.status,
        EntitlementStatus.premiumSubscription,
      );
      expect(gateway.completed, hasLength(1));
    });
  });

  group('expiré / révoqué', () {
    test('verdict serveur expiré : expiredOrRevoked', () async {
      gateway.owned = <PurchaseDetails>[fakePurchase()];
      final billing = makeService(
        validator: FakeServerValidator(<String, ValidationVerdict>{
          NovaProducts.subscriptionId: ValidationVerdict.expired(
            expiryDate: kNow.subtract(const Duration(days: 1)),
          ),
        }),
      );
      await billing.initialize();

      expect(
        billing.entitlement.status,
        EntitlementStatus.expiredOrRevoked,
      );
      expect(billing.entitlement.isPremium, isFalse);
    });

    test('verdict serveur révoqué (remboursement) : expiredOrRevoked',
        () async {
      gateway.owned = <PurchaseDetails>[
        fakePurchase(productId: NovaProducts.lifetimeId),
      ];
      final billing = makeService(
        validator: FakeServerValidator(<String, ValidationVerdict>{
          NovaProducts.lifetimeId:
              const ValidationVerdict.revoked(reason: 'remboursé'),
        }),
      );
      await billing.initialize();

      expect(
        billing.entitlement.status,
        EntitlementStatus.expiredOrRevoked,
      );
      expect(billing.entitlement.isPremium, isFalse);
    });

    test('verdict valide mais expiration passée : expiredOrRevoked', () async {
      gateway.owned = <PurchaseDetails>[fakePurchase()];
      final billing = makeService(
        validator: FakeServerValidator(<String, ValidationVerdict>{
          NovaProducts.subscriptionId: ValidationVerdict.valid(
            expiryDate: kNow.subtract(const Duration(hours: 1)),
            autoRenewing: false,
            basePlanId: 'monthly',
          ),
        }),
      );
      await billing.initialize();

      expect(
        billing.entitlement.status,
        EntitlementStatus.expiredOrRevoked,
      );
    });

    test(
        'abonnement disparu de la réponse Play à la restauration : '
        'expiredOrRevoked', () async {
      gateway.owned = <PurchaseDetails>[fakePurchase()];
      final billing = makeService();
      await billing.initialize();
      expect(billing.entitlement.isPremium, isTrue);

      gateway.owned = <PurchaseDetails>[];
      await billing.restore();

      expect(
        billing.entitlement.status,
        EntitlementStatus.expiredOrRevoked,
      );
      expect(billing.entitlement.isPremium, isFalse);
    });
  });

  group('restauration', () {
    test('restore retrouve le lifetime possédé', () async {
      final billing = makeService();
      await billing.initialize();
      expect(billing.entitlement.status, EntitlementStatus.free);

      gateway.owned = <PurchaseDetails>[
        fakePurchase(
          productId: NovaProducts.lifetimeId,
          status: PurchaseStatus.restored,
        ),
      ];
      await billing.restore();

      expect(billing.entitlement.status, EntitlementStatus.premiumLifetime);
      expect(events.last.kind, BillingEventKind.restored);
    });

    test('restore sans achat sur un compte gratuit : reste gratuit', () async {
      final billing = makeService();
      await billing.initialize();
      await billing.restore();

      expect(billing.entitlement.status, EntitlementStatus.free);
    });

    test('échec de réinterrogation : RestoreFailedException propagée',
        () async {
      final billing = makeService();
      await billing.initialize();
      gateway.queryOwnedError =
          const RestoreFailedException('Play injoignable');

      await expectLater(
        billing.restore(),
        throwsA(isA<RestoreFailedException>()),
      );
    });
  });

  group('validation', () {
    test(
        'validation indisponible : pending, pas Premium, achat non '
        'finalisé', () async {
      final billing = makeService(
        validator: FakeServerValidator(<String, ValidationVerdict>{
          NovaProducts.subscriptionId:
              const ValidationVerdict.unavailable(reason: 'backend HS'),
        }),
      );
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[fakePurchase()]);
      await flush();

      expect(billing.entitlement.status, EntitlementStatus.pending);
      expect(billing.entitlement.isPremium, isFalse);
      expect(gateway.completed, isEmpty);
      expect(events.last.error, isA<PurchaseValidationException>());
    });

    test('achat invalide (jeton absent) : rejeté, finalisé, gratuit', () async {
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[fakePurchase(token: '')]);
      await flush();

      expect(billing.entitlement.status, EntitlementStatus.free);
      expect(gateway.completed, hasLength(1));
      expect(events.last.error, isA<PurchaseValidationException>());
    });

    test('échec d\'acknowledge : droit conservé, erreur signalée', () async {
      gateway.completeError =
          const CompletePurchaseException('acknowledge refusé');
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[fakePurchase()]);
      await flush();

      expect(billing.entitlement.isPremium, isTrue);
      expect(events.last.kind, BillingEventKind.error);
      expect(events.last.error, isA<CompletePurchaseException>());
    });

    test('produit inconnu : finalisé sans droit', () async {
      final billing = makeService();
      await billing.initialize();

      gateway.emit(<PurchaseDetails>[
        fakePurchase(productId: 'autre_produit'),
      ]);
      await flush();

      expect(billing.entitlement.status, EntitlementStatus.free);
      expect(gateway.completed, hasLength(1));
    });
  });

  group('LocalProvisionalValidator', () {
    const validator = LocalProvisionalValidator();

    test('achat cohérent : valide avec autoRenewing', () async {
      final verdict = await validator.validate(
        PurchaseCandidate(
          productId: NovaProducts.subscriptionId,
          purchaseToken: 'token',
          localVerificationData: jsonEncode(<String, Object?>{
            'productId': NovaProducts.subscriptionId,
            'purchaseState': 1,
            'autoRenewing': true,
          }),
        ),
      );
      expect(verdict.isValid, isTrue);
      expect(verdict.autoRenewing, isTrue);
      expect(validator.source, ValidationSource.localProvisional);
    });

    test('purchaseState pending dans le JSON : verdict pending', () async {
      final verdict = await validator.validate(
        PurchaseCandidate(
          productId: NovaProducts.subscriptionId,
          purchaseToken: 'token',
          localVerificationData: jsonEncode(<String, Object?>{
            'productId': NovaProducts.subscriptionId,
            'purchaseState': 2,
          }),
        ),
      );
      expect(verdict.kind, ValidationVerdictKind.pending);
    });

    test('produit inconnu ou JSON incohérent : invalide', () async {
      final unknown = await validator.validate(
        const PurchaseCandidate(productId: 'x', purchaseToken: 'token'),
      );
      expect(unknown.kind, ValidationVerdictKind.invalid);

      final mismatch = await validator.validate(
        PurchaseCandidate(
          productId: NovaProducts.subscriptionId,
          purchaseToken: 'token',
          localVerificationData: jsonEncode(<String, Object?>{
            'productId': NovaProducts.lifetimeId,
            'purchaseState': 1,
          }),
        ),
      );
      expect(mismatch.kind, ValidationVerdictKind.invalid);
    });
  });

  group('EntitlementState.derive', () {
    ValidatedPurchase validated(
      String productId, {
      ValidationVerdict verdict = const ValidationVerdict.valid(),
    }) {
      return ValidatedPurchase(
        productId: productId,
        verdict: verdict,
        source: ValidationSource.server,
        validatedAt: kNow,
      );
    }

    test('lifetime actif prioritaire sur abonnement actif', () {
      final state = EntitlementState.derive(
        validated: <ValidatedPurchase>[
          validated(NovaProducts.subscriptionId),
          validated(NovaProducts.lifetimeId),
        ],
        now: kNow,
      );
      expect(state.status, EntitlementStatus.premiumLifetime);
    });

    test('pending prioritaire sur expiré, jamais Premium', () {
      final state = EntitlementState.derive(
        validated: <ValidatedPurchase>[
          validated(
            NovaProducts.subscriptionId,
            verdict: const ValidationVerdict.expired(),
          ),
        ],
        pendingProductIds: <String>{NovaProducts.lifetimeId},
        now: kNow,
      );
      expect(state.status, EntitlementStatus.pending);
      expect(state.isPremium, isFalse);
    });

    test('rien du tout : gratuit', () {
      final state = EntitlementState.derive(
        validated: const <ValidatedPurchase>[],
        now: kNow,
      );
      expect(state.status, EntitlementStatus.free);
    });
  });
}
