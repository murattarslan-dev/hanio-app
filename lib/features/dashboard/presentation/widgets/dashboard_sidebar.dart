import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/hanio_logo.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../data/module_item.dart';
import 'profile_menu.dart';

/// Web home ekraninin sol sidebar'i: logo/ad + modul listesi + altta profil.
class DashboardSidebar extends StatelessWidget {
  const DashboardSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final scheme = Theme.of(context).colorScheme;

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
                ListTile(
                  leading:
                      Icon(Icons.dashboard_outlined, color: scheme.primary),
                  title: const Text('Genel Bakış'),
                  selected: true,
                  selectedTileColor: scheme.primary.withValues(alpha: 0.08),
                  onTap: () {},
                ),
                for (final m in kModules)
                  ListTile(
                    leading: Icon(m.icon, color: m.color),
                    title: Text(m.title),
                    onTap: () => ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                          SnackBar(content: Text('${m.title} yakinda'))),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: CircleAvatar(child: Text(initialsOf(user?.name))),
            title: Text(user?.name ?? '', overflow: TextOverflow.ellipsis),
            subtitle: Text('Rol: ${user?.role ?? '-'}'),
            onTap: () => showProfileMenu(context),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
