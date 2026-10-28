import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/warehouses_list_page.dart';
import 'presentation/warehouse_detail_page.dart';

/// Depolar modulunun disa actigi TEK yuzey.
class WarehouseRoutes {
  WarehouseRoutes._();
  static const list = '/home/m/warehouses';
  static String detail(String id) => '/home/m/warehouses/$id';
}

List<RouteBase> warehouseRoutes() => [
      GoRoute(
        path: 'm/warehouses',
        pageBuilder: (_, s) =>
            fadePage(s, const WarehousesListPage(), key: 'm-warehouses'),
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, WarehouseDetailPage(id: s.pathParameters['id']!),
                key: 'warehouse-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension WarehouseNav on BuildContext {
  void goWarehouses() => go(WarehouseRoutes.list);
  void goWarehouseDetail(String id) => go(WarehouseRoutes.detail(id));
}
