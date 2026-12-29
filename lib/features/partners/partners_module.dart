import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/partners_list_page.dart';
import 'presentation/partner_detail_page.dart';
import 'presentation/partner_form_page.dart';

/// Partnerler modulunun disa actigi TEK yuzey.
/// Partner path'leri YALNIZCA burada tanimli; disaridan navigasyon
/// [PartnerNav] extension metodlariyla yapilir (sihirli string yok).
class PartnerRoutes {
  PartnerRoutes._();
  static const list = '/home/m/customers';
  static const create = '/home/m/customers/new';
  static String detail(String id) => '/home/m/customers/$id';
  static String edit(String id) => '/home/m/customers/$id/edit';
}

/// /home altina eklenecek partner rota agaci.
List<RouteBase> partnerRoutes() => [
      GoRoute(
        path: 'm/customers',
        pageBuilder: (_, s) =>
            fadePage(s, const PartnersListPage(), key: 'm-customers'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) =>
                fadePage(s, const PartnerFormPage(), key: 'partner-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, PartnerDetailPage(id: s.pathParameters['id']!),
                key: 'partner-${s.pathParameters['id']}'),
            routes: [
              GoRoute(
                path: 'edit',
                pageBuilder: (_, s) => fadePage(
                    s, PartnerFormPage(id: s.pathParameters['id']!),
                    key: 'partner-edit-${s.pathParameters['id']}'),
              ),
            ],
          ),
        ],
      ),
    ];

extension PartnerNav on BuildContext {
  void goPartners() => go(PartnerRoutes.list);
  void goNewPartner() => go(PartnerRoutes.create);
  void goPartnerDetail(String id) => go(PartnerRoutes.detail(id));

  /// Bulunulan ekranin (or. asistan sohbeti) ustune acar; geri oraya doner.
  Future<void> pushPartnerDetail(String id) =>
      push<void>(PartnerRoutes.detail(id));
  void goEditPartner(String id) => go(PartnerRoutes.edit(id));
}
