import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/leads_list_page.dart';
import 'presentation/lead_detail_page.dart';

/// Adaylar modulunun disa actigi TEK yuzey.
class LeadRoutes {
  LeadRoutes._();
  static const list = '/home/m/leads';

  /// Liste acilir acilmaz "Yeni aday" formu (hizli menu / anasayfa kisayolu).
  static const create = '/home/m/leads?new=1';
  static String detail(String id) => '/home/m/leads/$id';
}

List<RouteBase> leadRoutes() => [
      GoRoute(
        path: 'm/leads',
        pageBuilder: (_, s) => fadePage(
            s, LeadsListPage(openNew: s.uri.queryParameters['new'] == '1'),
            key: 'm-leads'),
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, LeadDetailPage(id: s.pathParameters['id']!),
                key: 'lead-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension LeadNav on BuildContext {
  void goLeads() => go(LeadRoutes.list);
  void goNewLead() => go(LeadRoutes.create);
  void goLeadDetail(String id) => go(LeadRoutes.detail(id));
}
