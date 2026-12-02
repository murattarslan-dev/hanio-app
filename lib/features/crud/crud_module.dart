import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../config/module_registry.dart';
import '../../core/router/route_transitions.dart';
import '../../core/widgets/hanio_ui.dart';
import '../../l10n/l10n.dart';
import 'presentation/crud_module_page.dart';

/// Generic CRUD modulu — ozel ekrani olmayan moduller icin (m/:key).
/// EN SONA eklenmeli ki ozel rotalar oncelikli olsun.
class CrudRoutes {
  CrudRoutes._();
  static String module(String key) => '/home/m/$key';
}

List<RouteBase> crudRoutes() => [
      GoRoute(
        path: 'm/:key',
        pageBuilder: (_, s) {
          final key = s.pathParameters['key'] ?? '';
          final cfg = moduleByKey(key);
          final child = cfg == null
              ? const _NotFound()
              : CrudModulePage(key: ValueKey('m-$key'), config: cfg);
          return fadePage(s, child, key: 'm-$key');
        },
      ),
    ];

extension CrudNav on BuildContext {
  void goModule(String key) => go(CrudRoutes.module(key));
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        body: Center(
            child: HanioEmptyState(
                icon: Icons.help_outline,
                title: context.l10n.crudModuleNotFoundTitle,
                subtitle: context.l10n.crudModuleNotFoundSubtitle)));
  }
}
