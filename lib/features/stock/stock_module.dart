import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/stock_movements_page.dart';

/// Stok/depo hareketleri modulunun disa actigi TEK yuzey.
class StockRoutes {
  StockRoutes._();
  static String movements({String? warehouseId}) => warehouseId != null
      ? '/home/stock-movements?warehouse_id=$warehouseId'
      : '/home/stock-movements';
}

List<RouteBase> stockRoutes() => [
      GoRoute(
        path: 'stock-movements',
        pageBuilder: (_, s) {
          final wh = s.uri.queryParameters['warehouse_id'];
          return fadePage(s, StockMovementsPage(warehouseId: wh),
              key: 'stock-movements-${wh ?? 'all'}');
        },
      ),
    ];

extension StockNav on BuildContext {
  void goStockMovements({String? warehouseId}) =>
      this.go(StockRoutes.movements(warehouseId: warehouseId));
}
