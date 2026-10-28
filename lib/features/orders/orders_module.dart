import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/orders_list_page.dart';
import 'presentation/order_detail_page.dart';
import 'presentation/order_form_page.dart';

/// Siparisler modulunun disa actigi TEK yuzey.
class OrderRoutes {
  OrderRoutes._();
  static const list = '/home/m/orders';
  static const create = '/home/m/orders/new';
  static String detail(String id) => '/home/m/orders/$id';
  static String edit(String id) => '/home/m/orders/$id/edit';
}

List<RouteBase> orderRoutes() => [
      GoRoute(
        path: 'm/orders',
        pageBuilder: (_, s) =>
            fadePage(s, const OrdersListPage(), key: 'm-orders'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) =>
                fadePage(s, const OrderFormPage(), key: 'order-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, OrderDetailPage(id: s.pathParameters['id']!),
                key: 'order-${s.pathParameters['id']}'),
            routes: [
              // Kaydedilmis taslak teklifi duzenleme.
              GoRoute(
                path: 'edit',
                pageBuilder: (_, s) => fadePage(
                    s, OrderFormPage(id: s.pathParameters['id']!),
                    key: 'order-edit-${s.pathParameters['id']}'),
              ),
            ],
          ),
        ],
      ),
    ];

extension OrderNav on BuildContext {
  void goOrders() => go(OrderRoutes.list);
  void goOrderDetail(String id) => go(OrderRoutes.detail(id));
  void goNewOrder() => go(OrderRoutes.create);
  void goEditOrder(String id) => go(OrderRoutes.edit(id));
  Future<bool?> pushNewOrder() => push<bool>(OrderRoutes.create);
}
