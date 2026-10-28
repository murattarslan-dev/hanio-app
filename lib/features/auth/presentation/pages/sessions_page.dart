import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../data/auth_repository.dart';
import '../../logic/auth_cubit.dart';

class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = sl<AuthRepository>().listSessions();
  }

  void _reload() {
    setState(() => _future = sl<AuthRepository>().listSessions());
  }

  String _fmt(dynamic v) {
    final s = v?.toString() ?? '';
    if (s.isEmpty) return '';
    return s.replaceFirst('T', ' ').split('.').first;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Oturumlar yuklenemedi'),
                  const SizedBox(height: 12),
                  FilledButton(
                      onPressed: _reload, child: const Text('Tekrar dene')),
                ],
              ),
            );
          }
          final list = snap.data ?? const [];
          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final s = list[i];
                    final current = s['current'] == true;
                    final title =
                        (s['device_name'] ?? s['device_os'] ?? 'Cihaz')
                            .toString();
                    final sub = [
                      if ((s['os_version'] ?? '').toString().isNotEmpty)
                        s['os_version'].toString(),
                      if ((s['app_version'] ?? '').toString().isNotEmpty)
                        'v${s['app_version']}',
                      if ((s['ip_address'] ?? '').toString().isNotEmpty)
                        s['ip_address'].toString(),
                      if (_fmt(s['last_used_at']).isNotEmpty)
                        'Son: ${_fmt(s['last_used_at'])}',
                    ].join('  ·  ');
                    return ListTile(
                      leading: Icon(
                          current ? Icons.smartphone : Icons.devices_other),
                      title: Row(
                        children: [
                          Flexible(
                              child:
                                  Text(title, overflow: TextOverflow.ellipsis)),
                          if (current) ...[
                            const SizedBox(width: 8),
                            const Chip(
                              label: Text('Bu cihaz'),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ],
                      ),
                      subtitle: sub.isEmpty ? null : Text(sub),
                      trailing: IconButton(
                        tooltip: current ? 'Bu cihazdan cik' : 'Oturumu kapat',
                        icon: const Icon(Icons.logout),
                        onPressed: () async {
                          if (current) {
                            context.read<AuthCubit>().logout();
                          } else {
                            await sl<AuthRepository>()
                                .revokeSession(s['id'].toString());
                            if (mounted) _reload();
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    onPressed: () => context.read<AuthCubit>().logout(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Tum cihazlardan cikis'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
