import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../config/module_registry.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../widgets/dashboard_body.dart';
import '../widgets/profile_menu.dart';

class HomeMobilePage extends StatelessWidget {
  const HomeMobilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const _ModulesDrawer(),
      body: SafeArea(child: const DashboardBody(showMenu: true)),
    );
  }
}

/// Mobilde modül navigasyonu (sidebar mobil karşılığı).
class _ModulesDrawer extends StatelessWidget {
  const _ModulesDrawer();

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final scheme = Theme.of(context).colorScheme;
    return Drawer(
      child: SafeArea(
        child: Column(children: [
          DrawerHeader(
            margin: EdgeInsets.zero,
            child: Row(children: [
              CircleAvatar(radius: 22, child: Text(initialsOf(user?.name))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(user?.name ?? '', style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                  Text('Rol: ${user?.role ?? '-'}', style: TextStyle(color: scheme.outline)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ListTile(
                  leading: Icon(Icons.dashboard_outlined, color: scheme.primary),
                  title: const Text('Genel Bakış'),
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/home');
                  },
                ),
                const Divider(height: 1),
                for (final c in kModuleConfigs)
                  ListTile(
                    leading: Icon(c.icon, color: c.color),
                    title: Text(c.title),
                    onTap: () {
                      Navigator.pop(context);
                      context.go(c.route);
                    },
                  ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.settings_outlined, color: scheme.outline),
                  title: const Text('Ayarlar'),
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/settings');
                  },
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
