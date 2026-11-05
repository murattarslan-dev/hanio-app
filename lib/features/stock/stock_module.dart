import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/count_detail_page.dart';
import 'presentation/counts_list_page.dart';
import 'presentation/expiring_page.dart';
import 'presentation/receipt_detail_page.dart';
import 'presentation/receipt_form_page.dart';
import 'presentation/receipts_list_page.dart';
import 'presentation/stock_movements_page.dart';

// Diger modullerin kullandigi yuzey: parti paneli, SKT etiketleri ve FEFO
// onerisi (depo detayi, teslimat). Ic dosyalara dogrudan import edilmez.
export 'logic/stock_lots.dart'
    show
        LotBalance,
        LotPick,
        suggestFefo,
        parseDay,
        dayLabel,
        dayParam,
        daysLeft,
        isExpired,
        stockReasonLabels,
        stockMoveTypeLabels,
        stockMoveLabel;
export 'presentation/widgets/expiry_chip.dart' show ExpiryChip, LotChip;
export 'presentation/widgets/lots_sheet.dart' show showLotsSheet;

/// Stok/depo hareketleri modulunun disa actigi TEK yuzey.
class StockRoutes {
  StockRoutes._();
  static String movements({String? warehouseId}) => warehouseId != null
      ? '/home/stock-movements?warehouse_id=$warehouseId'
      : '/home/stock-movements';
  static const receipts = '/home/stock-receipts';
  static String receiptsFor({String? warehouseId}) =>
      warehouseId != null ? '$receipts?warehouse_id=$warehouseId' : receipts;
  static const receiptCreate = '/home/stock-receipts/new';
  static const expiringAll = '/home/stock-expiring';
  static String newReceipt({String? warehouseId}) => warehouseId != null
      ? '$receiptCreate?warehouse_id=$warehouseId'
      : receiptCreate;
  static String receipt(String id) => '/home/stock-receipts/$id';
  static const counts = '/home/stock-counts';
  static String count(String id) => '/home/stock-counts/$id';
  static String expiring({String? warehouseId}) => warehouseId != null
      ? '$expiringAll?warehouse_id=$warehouseId'
      : expiringAll;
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
      GoRoute(
        path: 'stock-receipts',
        pageBuilder: (_, s) {
          final wh = s.uri.queryParameters['warehouse_id'];
          return fadePage(s, ReceiptsListPage(warehouseId: wh),
              key: 'stock-receipts-${wh ?? 'all'}');
        },
        routes: [
          // Sabit alt rota ':id'den ONCE.
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) {
              final wh = s.uri.queryParameters['warehouse_id'];
              return fadePage(s, ReceiptFormPage(warehouseId: wh),
                  key: 'stock-receipt-new-${wh ?? ''}');
            },
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, ReceiptDetailPage(id: s.pathParameters['id']!),
                key: 'stock-receipt-${s.pathParameters['id']}'),
          ),
        ],
      ),
      GoRoute(
        path: 'stock-counts',
        pageBuilder: (_, s) =>
            fadePage(s, const CountsListPage(), key: 'stock-counts'),
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, CountDetailPage(id: s.pathParameters['id']!),
                key: 'stock-count-${s.pathParameters['id']}'),
          ),
        ],
      ),
      GoRoute(
        path: 'stock-expiring',
        pageBuilder: (_, s) {
          final wh = s.uri.queryParameters['warehouse_id'];
          return fadePage(s, ExpiringPage(warehouseId: wh),
              key: 'stock-expiring-${wh ?? 'all'}');
        },
      ),
    ];

extension StockNav on BuildContext {
  void goStockMovements({String? warehouseId}) =>
      go(StockRoutes.movements(warehouseId: warehouseId));
  void goStockReceipts({String? warehouseId}) =>
      go(StockRoutes.receiptsFor(warehouseId: warehouseId));
  void goNewStockReceipt({String? warehouseId}) =>
      go(StockRoutes.newReceipt(warehouseId: warehouseId));
  void goStockReceiptDetail(String id) => go(StockRoutes.receipt(id));
  void goStockCounts() => go(StockRoutes.counts);
  void goStockCountDetail(String id) => go(StockRoutes.count(id));
  void goStockExpiring({String? warehouseId}) =>
      go(StockRoutes.expiring(warehouseId: warehouseId));
}
