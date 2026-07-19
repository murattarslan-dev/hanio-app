import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/settings_repository.dart';

class TeamPage extends StatefulWidget {
  const TeamPage({super.key});

  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  final _repo = SettingsRepository();
  List<Map<String, dynamic>> _users = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await _repo.teamUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _invite() async {
    final nameC = TextEditingController();
    final emailC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çalışan davet et'),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Ad Soyad')),
            const SizedBox(height: 12),
            TextField(controller: emailC, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-posta')),
            const SizedBox(height: 8),
            const Text('Davet e-postası ve giriş kodu gönderilir.', style: TextStyle(fontSize: 12)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Davet et')),
        ],
      ),
    );
    if (ok != true) return;
    if (nameC.text.trim().isEmpty || emailC.text.trim().isEmpty) {
      _snack('Ad ve e-posta gerekli');
      return;
    }
    try {
      await _repo.inviteUser(name: nameC.text.trim(), email: emailC.text.trim());
      await _load();
      _snack('Davet gönderildi');
    } catch (e) {
      _snack(apiErrorMessage(e));
    }
  }

  Future<void> _remove(Map<String, dynamic> u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çalışanı çıkar'),
        content: Text('${u['name'] ?? u['email']} şirketten çıkarılacak ve erişimi kesilecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Çıkar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.removeUser(u['id'].toString());
      await _load();
      _snack('Çalışan çıkarıldı');
    } catch (e) {
      _snack(apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final meId = context.select((AuthCubit c) => c.state.user?.id);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ekip / Çalışanlar'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/settings')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _invite,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Davet et'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _users.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final u = _users[i];
                          final role = (u['role'] ?? '').toString();
                          final isOwner = role == 'owner';
                          final active = u['is_active'] != false;
                          final isMe = u['id']?.toString() == meId;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isOwner ? const Color(0xFF0F6E56) : scheme.surfaceContainerHighest,
                              child: Text(_initials((u['name'] ?? '').toString()),
                                  style: TextStyle(color: isOwner ? Colors.white : scheme.onSurface, fontWeight: FontWeight.w700, fontSize: 13)),
                            ),
                            title: Row(children: [
                              Flexible(child: Text((u['name'] ?? '').toString(), overflow: TextOverflow.ellipsis)),
                              if (isMe) ...[
                                const SizedBox(width: 6),
                                Text('(sen)', style: TextStyle(fontSize: 12, color: scheme.outline)),
                              ],
                            ]),
                            subtitle: Text((u['email'] ?? '').toString()),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              _tag(isOwner ? 'Sahip' : 'Çalışan', isOwner ? const Color(0xFF0F6E56) : const Color(0xFF64748B)),
                              if (!active) ...[const SizedBox(width: 6), _tag('Bekliyor', const Color(0xFFD97706))],
                              if (!isOwner && !isMe)
                                IconButton(
                                  tooltip: 'Çıkar',
                                  icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFDC2626)),
                                  onPressed: () => _remove(u),
                                ),
                            ]),
                          );
                        },
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _tag(String t, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
      );

  String _initials(String name) {
    if (name.trim().isEmpty) return '?';
    return name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
  }
}
