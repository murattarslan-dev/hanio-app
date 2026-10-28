import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/exchange_form_page.dart';
import 'presentation/return_detail_page.dart';
import 'presentation/return_form_page.dart';
import 'presentation/returns_list_page.dart';
import 'presentation/scan_page.dart';

/// Iade / degisim modulunun disa actigi TEK yuzey.
class ReturnRoutes {
  ReturnRoutes._();
  static const list = '/home/m/returns';
  static const create = '/home/m/returns/new';
  static const exchange = '/home/m/returns/exchange';
  static const scan = '/home/m/returns/scan';
  static String detail(String id) => '/home/m/returns/$id';
}

String _withQuery(String path, Map<String, String?> q) {
  final params = {
    for (final e in q.entries)
      if (e.value != null && e.value!.isNotEmpty) e.key: e.value!
  };
  return params.isEmpty
      ? path
      : Uri(path: path, queryParameters: params).toString();
}

List<RouteBase> returnRoutes() => [
      GoRoute(
        path: 'm/returns',
        pageBuilder: (_, s) =>
            fadePage(s, const ReturnsListPage(), key: 'm-returns'),
        routes: [
          // Sabit alt rotalar ':id'den ONCE.
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) {
              final q = s.uri.queryParameters;
              return fadePage(
                s,
                ReturnFormPage(
                  customerId: q['customer_id'],
                  orderId: q['order_id'],
                  productId: q['product_id'],
                  direction: q['direction'] ?? 'sale',
                ),
                key: 'return-new-${s.uri.query}',
              );
            },
          ),
          GoRoute(
            path: 'exchange',
            pageBuilder: (_, s) {
              final q = s.uri.queryParameters;
              return fadePage(
                s,
                ExchangeFormPage(
                    customerId: q['customer_id'],
                    productId: q['product_id'],
                    side: q['side'] ?? 'in'),
                key: 'exchange-new-${s.uri.query}',
              );
            },
          ),
          GoRoute(
            path: 'scan',
            pageBuilder: (_, s) =>
                fadePage(s, const ScanPage(), key: 'returns-scan'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, ReturnDetailPage(id: s.pathParameters['id']!),
                key: 'return-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension ReturnNav on BuildContext {
  void goReturns() => go(ReturnRoutes.list);
  void goReturnDetail(String id) => go(ReturnRoutes.detail(id));
  void goScan() => go(ReturnRoutes.scan);

  /// Iade formu; siparis detayindan [orderId]+[customerId], barkoddan [productId] ile.
  /// [direction]: sale (musteri iadesi) | purchase (tedarikciye alis iadesi).
  void goNewReturn(
          {String? customerId,
          String? orderId,
          String? productId,
          String direction = 'sale'}) =>
      go(_withQuery(ReturnRoutes.create, {
        'customer_id': customerId,
        'order_id': orderId,
        'product_id': productId,
        if (direction == 'purchase') 'direction': direction,
      }));

  /// Degisim formu; barkoddan gelince [productId] alinan ([side] = in) ya da verilen (out) olarak eklenir.
  void goNewExchange(
          {String? customerId, String? productId, String side = 'in'}) =>
      go(_withQuery(ReturnRoutes.exchange, {
        'customer_id': customerId,
        'product_id': productId,
        if (productId != null) 'side': side
      }));
}
