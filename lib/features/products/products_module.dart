import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/products_list_page.dart';
import 'presentation/product_detail_page.dart';
import 'presentation/product_form_page.dart';

/// Urunler modulunun disa actigi TEK yuzey.
class ProductRoutes {
  ProductRoutes._();
  static const list = '/home/m/products';
  static const create = '/home/m/products/new';
  static String detail(String id) => '/home/m/products/$id';
  static String edit(String id) => '/home/m/products/$id/edit';
}

List<RouteBase> productRoutes() => [
      GoRoute(
        path: 'm/products',
        pageBuilder: (_, s) => fadePage(s, const ProductsListPage(), key: 'm-products'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) => fadePage(s, const ProductFormPage(), key: 'product-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(s, ProductDetailPage(id: s.pathParameters['id']!),
                key: 'product-${s.pathParameters['id']}'),
            routes: [
              GoRoute(
                path: 'edit',
                pageBuilder: (_, s) => fadePage(s, ProductFormPage(id: s.pathParameters['id']!),
                    key: 'product-edit-${s.pathParameters['id']}'),
              ),
            ],
          ),
        ],
      ),
    ];

extension ProductNav on BuildContext {
  void goProducts() => this.go(ProductRoutes.list);
  void goNewProduct() => this.go(ProductRoutes.create);
  void goProductDetail(String id) => this.go(ProductRoutes.detail(id));
  void goEditProduct(String id) => this.go(ProductRoutes.edit(id));
}
