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
}

List<RouteBase> orderRoutes() => [
      GoRoute(
        path: 'm/orders',
        pageBuilder: (_, s) => fadePage(s, const OrdersListPage(), key: 'm-orders'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) => fadePage(s, const OrderFormPage(), key: 'order-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(s, OrderDetailPage(id: s.pathParameters['id']!),
                key: 'order-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension OrderNav on BuildContext {
  void goOrders() => this.go(OrderRoutes.list);
  void goOrderDetail(String id) => this.go(OrderRoutes.detail(id));
  void goNewOrder() => this.go(OrderRoutes.create);
  Future<bool?> pushNewOrder() => this.push<bool>(OrderRoutes.create);
}
