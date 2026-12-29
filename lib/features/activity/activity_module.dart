import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'logic/activity_filter.dart';
import 'presentation/activity_page.dart';

// Detay sayfalari (siparis, tahsilat ...) iptal edilmis kayitta yeniden aktif
// etme / kalici silme kartini buradan alir.
export 'presentation/widgets/lifecycle_actions.dart'
    show LifecycleActionsCard, runLifecycleAction, sessionIsOwner;

/// Islem gecmisi modulunun disa actigi TEK yuzey.
class ActivityRoutes {
  ActivityRoutes._();
  static const list = '/home/activity';
}

List<RouteBase> activityRoutes() => [
      GoRoute(
        path: 'activity',
        pageBuilder: (_, s) {
          final q = s.uri.queryParameters;
          final mods = (q['module'] ?? '')
              .split(',')
              .where((m) => kActivityModules.contains(m))
              .toSet();
          return fadePage(
            s,
            ActivityPage(
              initial: ActivityFilter(
                modules: mods,
                customerId: q['customer_id'],
                customerName: q['customer_name'],
                state: q['state'] == 'cancelled' || q['state'] == 'active'
                    ? q['state']!
                    : '',
              ),
            ),
            key: 'activity-${s.uri.query}',
          );
        },
      ),
    ];

extension ActivityNav on BuildContext {
  /// Bulunulan ekranin ustune acar; geri oraya doner.
  Future<void> pushActivity() => push<void>(ActivityRoutes.list);

  /// Islem gecmisi; istenirse bir partnerin ([customerId]) ya da modullerin
  /// islemleriyle filtreli acilir.
  void goActivity(
      {String? customerId, String? customerName, Set<String>? modules}) {
    final q = <String, String>{
      if (customerId != null) 'customer_id': customerId,
      if (customerName != null) 'customer_name': customerName,
      if (modules != null && modules.isNotEmpty) 'module': modules.join(','),
    };
    go(q.isEmpty
        ? ActivityRoutes.list
        : Uri(path: ActivityRoutes.list, queryParameters: q).toString());
  }
}
