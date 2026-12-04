import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

import '../logic/credit_packages.dart';

/// Magazadan gelen satin alma olayi (Play'den bagimsiz; test icin sade).
enum StorePurchaseState { pending, purchased, error, canceled }

class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.token,
    required this.state,
    this.error,
    this.raw,
  });

  final String productId;
  final String token; // Play purchaseToken
  final StorePurchaseState state;
  final String? error;
  final Object? raw; // PurchaseDetails (completePurchase icin)
}

/// Uygulama ici satin alma arayuzu. Gercegi [PlayCreditStore]; testler sahte verir.
abstract class CreditStore {
  Stream<List<StorePurchase>> get purchases;
  Future<bool> available();

  /// Urun kimligi -> Play fiyati (sayisal tutar + para birimi + yerel metin);
  /// bulunamayanlar yoktur.
  Future<Map<String, StorePrice>> prices(Set<String> productIds);

  /// Satin almayi baslatir. [accountId] = sirket kimligi (API dogrular).
  Future<bool> buy(String productId, String accountId);

  /// Play'e islemin bittigini bildirir (API zaten tuketir; burada onay).
  Future<void> complete(StorePurchase p);

  /// Tamamlanmamis (dogrulanmamis) satin almalari yeniden akisa verir.
  Future<void> restore();
}

class PlayCreditStore implements CreditStore {
  PlayCreditStore([InAppPurchase? iap]) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final Map<String, ProductDetails> _products = {};

  @override
  Stream<List<StorePurchase>> get purchases =>
      _iap.purchaseStream.map((list) => [for (final d in list) _map(d)]);

  StorePurchase _map(PurchaseDetails d) {
    final state = switch (d.status) {
      PurchaseStatus.pending => StorePurchaseState.pending,
      // restored: tuketilmemis eski satin alma; API idempotent, dogrulanir.
      PurchaseStatus.purchased ||
      PurchaseStatus.restored =>
        StorePurchaseState.purchased,
      PurchaseStatus.canceled => StorePurchaseState.canceled,
      PurchaseStatus.error => StorePurchaseState.error,
    };
    return StorePurchase(
      productId: d.productID,
      token: d.verificationData.serverVerificationData,
      state: state,
      error: d.error?.message,
      raw: d,
    );
  }

  @override
  Future<bool> available() => _iap.isAvailable();

  @override
  Future<Map<String, StorePrice>> prices(Set<String> productIds) async {
    final r = await _iap.queryProductDetails(productIds);
    for (final p in r.productDetails) {
      _products[p.id] = p;
    }
    return {
      for (final p in r.productDetails)
        p.id: StorePrice(
            amount: p.rawPrice, currency: p.currencyCode, text: p.price),
    };
  }

  @override
  Future<bool> buy(String productId, String accountId) async {
    var p = _products[productId];
    if (p == null) {
      await prices({productId});
      p = _products[productId];
    }
    if (p == null) return false;
    // autoConsume kapali: hak API'de yazilmadan urun tuketilmesin.
    return _iap.buyConsumable(
      purchaseParam:
          PurchaseParam(productDetails: p, applicationUserName: accountId),
      autoConsume: false,
    );
  }

  @override
  Future<void> complete(StorePurchase p) async {
    final d = p.raw;
    if (d is PurchaseDetails && d.pendingCompletePurchase) {
      await _iap.completePurchase(d);
    }
  }

  @override
  Future<void> restore() => _iap.restorePurchases();
}
