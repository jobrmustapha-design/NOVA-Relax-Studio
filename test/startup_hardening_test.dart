import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:nova_relax_studio/business/billing_service.dart';
import 'package:nova_relax_studio/business/products.dart';
import 'package:nova_relax_studio/core/settings.dart';

/// Gateway qui échoue comme Play sur un APK installé hors store, tant
/// que les produits n'existent pas dans Play Console (crash Redmi
/// du 15/12/2026 sur la V4.0.0 : initialize() levait, l'appel
/// unawaited sans catch fermait l'application au lancement).
class ThrowingBillingGateway implements BillingGateway {
  ThrowingBillingGateway({required this.failAt});

  /// Étape qui lève : 'available', 'products' ou 'owned'.
  final String failAt;

  // ignore: close_sinks
  final StreamController<List<PurchaseDetails>> _controller =
      StreamController<List<PurchaseDetails>>.broadcast();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _controller.stream;

  @override
  Future<bool> isAvailable() async {
    if (failAt == 'available') {
      throw StateError('billing unavailable (sideload)');
    }
    return true;
  }

  @override
  Future<ProductCatalog> queryProducts() async {
    if (failAt == 'products') {
      throw StateError('products not found in Play Console');
    }
    return const ProductCatalog(offers: <PremiumOffer>[], notFoundIds: []);
  }

  @override
  Future<bool> buy(PremiumOffer offer, {String? applicationUserName}) async =>
      false;

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<List<PurchaseDetails>> queryOwnedPurchases() async {
    if (failAt == 'owned') {
      throw StateError('queryPastPurchases failed');
    }
    return const <PurchaseDetails>[];
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}
}

void main() {
  group('safeInitialize (démarrage hors store)', () {
    for (final failAt in <String>['available', 'products', 'owned']) {
      test('échec à l\'étape $failAt : pas d\'exception, mode gratuit',
          () async {
        final billing = BillingService(
          gateway: ThrowingBillingGateway(failAt: failAt),
        );
        final ok = await billing.safeInitialize();
        expect(ok, isFalse);
        expect(billing.storeAvailable, isFalse);
        expect(billing.entitlement.isPremium, isFalse);
      });
    }

    test('store muet : le timeout absorbe sans exception', () async {
      final billing = BillingService(
        gateway: _HangingBillingGateway(),
      );
      final ok = await billing.safeInitialize(
        timeout: const Duration(milliseconds: 50),
      );
      expect(ok, isFalse);
      expect(billing.entitlement.isPremium, isFalse);
    });
  });

  test('NovaSettings.inMemory fournit des réglages utilisables', () {
    final settings = NovaSettings.inMemory();
    expect(settings.dark, isTrue);
    expect(settings.language, 'en');
  });
}

class _HangingBillingGateway extends ThrowingBillingGateway {
  _HangingBillingGateway() : super(failAt: 'none');

  @override
  Future<bool> isAvailable() => Completer<bool>().future;
}
