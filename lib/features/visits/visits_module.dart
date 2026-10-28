import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/visits_list_page.dart';
import 'presentation/visit_detail_page.dart';

/// Ziyaretler modulunun disa actigi TEK yuzey.
class VisitRoutes {
  VisitRoutes._();
  static const list = '/home/m/visits';
  static String detail(String id) => '/home/m/visits/$id';
}

List<RouteBase> visitRoutes() => [
      GoRoute(
        path: 'm/visits',
        pageBuilder: (_, s) =>
            fadePage(s, const VisitsListPage(), key: 'm-visits'),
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
  void goVisitDetail(String id) => go(VisitRoutes.detail(id));
}
