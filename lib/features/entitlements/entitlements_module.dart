import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/serials_page.dart';

// Diger modullerin kullandigi yuzey: musteri haklari karti (partner profili)
// ve seri/lot girisi (siparis teslimati). Ic dosyalara dogrudan import edilmez.
export 'presentation/widgets/customer_entitlements_card.dart'
    show CustomerEntitlementsCard;
export 'presentation/widgets/serial_entry.dart'
    show SerialEntry, SerialEntryController;

/// Haklar & seri/lot (UTS) takibi modulunun disa actigi TEK yuzey.
class SerialRoutes {
  SerialRoutes._();
  static const list = '/home/m/serials';
  static String forCustomer(String id) => '$list?customer_id=$id';
}

List<RouteBase> serialRoutes() => [
      GoRoute(
        path: 'm/serials',
        pageBuilder: (_, s) {
          final cid = s.uri.queryParameters['customer_id'];
          return fadePage(s, SerialsPage(key: ValueKey(cid), customerId: cid),
              key: 'm-serials-${cid ?? ''}');
        },
      ),
    ];

extension SerialNav on BuildContext {
  /// Seri/lot takibi; [customerId] verilirse o musteriyle sinirli acilir.
  void goSerials({String? customerId}) => go(customerId == null
      ? SerialRoutes.list
      : SerialRoutes.forCustomer(customerId));
}
