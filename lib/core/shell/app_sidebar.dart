import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../config/module_registry.dart';
import '../../features/activity/activity_module.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/dashboard/presentation/widgets/profile_menu.dart'
    show initialsOf;
import '../../l10n/l10n.dart';
import '../widgets/hanio_logo.dart';
import '../../features/calendar/calendar_module.dart';
import '../../features/dashboard/dashboard_module.dart';
import '../../features/settings/settings_module.dart';

/// Web'de tum modullerde sabit duran sol menu (secili oge vurgulu).
class AppSidebar extends StatelessWidget {
  const AppSidebar({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;

    return Container(
      width: 264,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Row(
              children: [
                const HanioLogo(size: 30),
                const SizedBox(width: 10),
                Text('Hanio',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _navTile(context, Icons.dashboard_outlined, l.coreShellOverview,
                    HomeRoutes.home, scheme.primary),
                _navTile(
                    context,
                    Icons.calendar_month_outlined,
                    l.coreShellCalendar,
                    CalendarRoutes.calendar,
                    scheme.primary),
                _navTile(context, Icons.history, l.coreShellActivity,
                    ActivityRoutes.list, scheme.primary),
                for (final c in kModuleConfigs)
                  _navTile(
                      context, c.icon, moduleTitle(l, c), c.route, c.color),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: CircleAvatar(child: Text(initialsOf(user?.name))),
            title: Text(user?.name ?? '', overflow: TextOverflow.ellipsis),
            subtitle: Text(l.coreShellRole(user?.role ?? '-')),
            trailing: const Icon(Icons.settings_outlined, size: 18),
            onTap: () => context.goSettings(),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _navTile(BuildContext context, IconData icon, String title,
      String route, Color color) {
    final scheme = Theme.of(context).colorScheme;
    final selected = location == route;
    return ListTile(
      leading: Icon(icon, color: selected ? scheme.primary : color),
      title: Text(title),
      selected: selected,
      selectedTileColor: scheme.primary.withValues(alpha: 0.08),
      onTap: () => context.go(route),
    );
  }
}
