import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../../settings/settings_module.dart';

String initialsOf(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  return name.trim().split(' ').map((e) => e[0]).take(2).join().toUpperCase();
}

/// Profil menusu: kullanici bilgisi + cikis.
Future<void> showProfileMenu(BuildContext context) {
  final auth = context.read<AuthCubit>();
  final user = auth.state.user;
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: CircleAvatar(child: Text(initialsOf(user?.name))),
            title: Text(user?.name ?? ''),
            subtitle: Text(user?.email ?? ''),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.devices_outlined),
            title: const Text('Cihazlar / Oturumlar'),
            onTap: () {
              Navigator.pop(ctx);
              context.goSessions();
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Cikis'),
            onTap: () {
              Navigator.pop(ctx);
              auth.logout();
            },
          ),
        ],
      ),
    ),
  );
}
