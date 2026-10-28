import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/bundle_detail_page.dart';
import 'presentation/bundle_form_page.dart';
import 'presentation/bundles_list_page.dart';

// Diger modullerin (teklif formu) kullandigi yuzey: paket/urun secicileri
// ve sunucuyla birebir fiyat dagitimi. Ic dosyalara dogrudan import edilmez.
export 'data/bundle_pricing.dart'
    show allocateBundle, BundleLine, categoryOf, categoryProduct;
export 'data/bundle_repository.dart' show bundleLinesOf;
export 'presentation/widgets/bundle_picker_sheet.dart' show showBundlePicker;
export 'presentation/widgets/bundle_ui.dart' show CategoryBadge;
export 'presentation/widgets/category_picker_sheet.dart'
    show showCategoryPicker;
export 'presentation/widgets/product_picker_sheet.dart' show showProductPicker;

/// Urun paketleri modulunun disa actigi TEK yuzey.
class BundleRoutes {
  BundleRoutes._();
  static const list = '/home/m/bundles';
  static const create = '/home/m/bundles/new';
  static String detail(String id) => '/home/m/bundles/$id';
  static String edit(String id) => '/home/m/bundles/$id/edit';
}

List<RouteBase> bundleRoutes() => [
      GoRoute(
        path: 'm/bundles',
        pageBuilder: (_, s) =>
            fadePage(s, const BundlesListPage(), key: 'm-bundles'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) =>
                fadePage(s, const BundleFormPage(), key: 'bundle-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, BundleDetailPage(id: s.pathParameters['id']!),
                key: 'bundle-${s.pathParameters['id']}'),
            routes: [
              GoRoute(
                path: 'edit',
                pageBuilder: (_, s) => fadePage(
                    s, BundleFormPage(id: s.pathParameters['id']!),
                    key: 'bundle-edit-${s.pathParameters['id']}'),
              ),
            ],
          ),
        ],
      ),
    ];

extension BundleNav on BuildContext {
  void goBundles() => go(BundleRoutes.list);
  void goNewBundle() => go(BundleRoutes.create);
  void goBundleDetail(String id) => go(BundleRoutes.detail(id));
  void goEditBundle(String id) => go(BundleRoutes.edit(id));
}
