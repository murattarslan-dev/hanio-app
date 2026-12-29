import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/visits_list_page.dart';
import 'presentation/visit_detail_page.dart';

/// Ziyaretler modulunun disa actigi TEK yuzey.
class VisitRoutes {
  VisitRoutes._();
  static const list = '/home/m/visits';

  /// Liste acilir acilmaz "Yeni ziyaret" formu (hizli menu / anasayfa kisayolu).
  static const create = '/home/m/visits?new=1';
  static String detail(String id) => '/home/m/visits/$id';
}

List<RouteBase> visitRoutes() => [
      GoRoute(
        path: 'm/visits',
        pageBuilder: (_, s) => fadePage(
            s, VisitsListPage(openNew: s.uri.queryParameters['new'] == '1'),
            key: 'm-visits'),
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, VisitDetailPage(id: s.pathParameters['id']!),
                key: 'visit-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension VisitNav on BuildContext {
  void goVisits() => go(VisitRoutes.list);
  void goNewVisit() => go(VisitRoutes.create);
  void goVisitDetail(String id) => go(VisitRoutes.detail(id));

  /// Bulunulan ekranin (or. asistan sohbeti) ustune acar; geri oraya doner.
  Future<void> pushVisitDetail(String id) => push<void>(VisitRoutes.detail(id));
}
