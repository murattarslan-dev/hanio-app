import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/daily_report_page.dart';
import 'presentation/notification_prefs_page.dart';
import 'presentation/notifications_page.dart';

/// Bildirimler modulunun disa actigi TEK yuzey (kutu + push tercihleri).
/// Dokununca hedefe gitme: logic/notification_target.dart.
class NotificationRoutes {
  NotificationRoutes._();
  static const list = '/home/notifications';
  static const prefs = '/home/notifications/prefs';
  static String detail(String id) => '/home/notifications/$id';
}

List<RouteBase> notificationRoutes() => [
      GoRoute(
        path: 'notifications',
        pageBuilder: (_, s) =>
            fadePage(s, const NotificationsPage(), key: 'notifications'),
        routes: [
          GoRoute(
            path: 'prefs',
            pageBuilder: (_, s) => fadePage(s, const NotificationPrefsPage(),
                key: 'notification-prefs'),
          ),
          // Icerigi kaydin kendisinde olan bildirim (gunluk rapor). prefs'ten SONRA.
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, DailyReportPage(id: s.pathParameters['id']!),
                key: 'notification-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension NotificationNav on BuildContext {
  void goNotifications() => go(NotificationRoutes.list);
  void goNotificationPrefs() => go(NotificationRoutes.prefs);
  void goNotificationDetail(String id) => go(NotificationRoutes.detail(id));
}
