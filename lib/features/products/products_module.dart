import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import '../../core/utils/barcode.dart';
import 'presentation/products_list_page.dart';
import 'presentation/product_detail_page.dart';
import 'presentation/product_form_page.dart';

// Kademeli fiyat kurali (siparis formu satir fiyatinda kullanir).
export 'logic/price_tiers.dart'
    show PriceTier, parsePriceTiers, activeTier, nextTier, breakEvenUnitPrice;

/// Urunler modulunun disa actigi TEK yuzey.
class ProductRoutes {
  ProductRoutes._();
  static const list = '/home/m/products';
  static const create = '/home/m/products/new';

  /// Kritik stoktaki urunler (liste "Kritik stok" filtresiyle acilir).
  static const lowStock = '/home/m/products?low_stock=1';

  /// Okutulan barkoddan yeni urun: barkod (ve varsa takip turu) dolu gelir,
  /// kayitta form kapanir ve olusan urunun id'si cagirana doner.
  static String createFromScan(String barcode, {String? tracking}) =>
      Uri(path: create, queryParameters: {
        'barcode': barcode,
        if (tracking != null) 'tracking': tracking,
        'ret': '1',
      }).toString();
  static String detail(String id) => '/home/m/products/$id';
  static String edit(String id) => '/home/m/products/$id/edit';
}

List<RouteBase> productRoutes() => [
      GoRoute(
        path: 'm/products',
        pageBuilder: (_, s) {
          final low = s.uri.queryParameters['low_stock'] == '1';
          return fadePage(s, ProductsListPage(lowStock: low),
              key: low ? 'm-products-low' : 'm-products');
        },
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) => fadePage(
                s,
                ProductFormPage(
                  initialBarcode: s.uri.queryParameters['barcode'],
                  initialTracking: s.uri.queryParameters['tracking'],
                  returnId: s.uri.queryParameters['ret'] == '1',
                ),
                key: 'product-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, ProductDetailPage(id: s.pathParameters['id']!),
                key: 'product-${s.pathParameters['id']}'),
            routes: [
              GoRoute(
                path: 'edit',
                pageBuilder: (_, s) => fadePage(
                    s, ProductFormPage(id: s.pathParameters['id']!),
                    key: 'product-edit-${s.pathParameters['id']}'),
              ),
            ],
          ),
        ],
      ),
    ];

extension ProductNav on BuildContext {
  void goProducts() => go(ProductRoutes.list);
  void goProductsLowStock() => go(ProductRoutes.lowStock);
  void goNewProduct() => go(ProductRoutes.create);

  /// Barkod taramasinda bulunamayan urunu ekle; kaydedilirse urun id'si doner.
  Future<String?> pushNewProductFromScan(String raw) =>
      push<String>(ProductRoutes.createFromScan(productBarcodeOf(raw),
          tracking: trackingOf(raw)));
  void goProductDetail(String id) => go(ProductRoutes.detail(id));

  /// Bulunulan ekranin (or. asistan sohbeti) ustune acar; geri oraya doner.
  Future<void> pushProductDetail(String id) =>
      push<void>(ProductRoutes.detail(id));
  void goEditProduct(String id) => go(ProductRoutes.edit(id));
}
