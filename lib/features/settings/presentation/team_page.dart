import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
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
      // Bekleyen davetler listenin sonunda "Davet bekliyor" olarak gorunur;
      // kisi davet koduyla ilk giris yapinca calisan olur.
      final invitations = await _repo.teamInvitations();
      if (!mounted) return;
      setState(() {
        _users = [
          ...users,
          ...invitations.map((i) => {
                ...i,
                'invitation': true,
                'is_active': false,
                'role': i['role'] ?? 'employee'
              }),
        ];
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

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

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
            TextField(
                controller: nameC,
                decoration: const InputDecoration(labelText: 'Ad Soyad')),
            const SizedBox(height: 12),
            TextField(
                controller: emailC,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-posta')),
            const SizedBox(height: 8),
            const Text('Davet e-postası ve giriş kodu gönderilir.',
                style: TextStyle(fontSize: 12)),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Davet et')),
        ],
      ),
    );
    if (ok != true) return;
    if (nameC.text.trim().isEmpty || emailC.text.trim().isEmpty) {
      _snack('Ad ve e-posta gerekli');
      return;
    }
    try {
      await _repo.inviteUser(
          name: nameC.text.trim(), email: emailC.text.trim());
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
        title: Text(
            u['invitation'] == true ? 'Daveti geri çek' : 'Çalışanı çıkar'),
        content: Text(u['invitation'] == true
            ? '${u['email']} için gönderilen davet geri çekilecek; davet kodu geçersiz olur.'
            : '${u['name'] ?? u['email']} şirketten çıkarılacak ve erişimi kesilecek.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: context.palette.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Çıkar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (u['invitation'] == true) {
        await _repo.revokeInvitation(u['id'].toString());
        await _load();
        _snack('Davet geri çekildi');
        return;
      }
      await _repo.removeUser(u['id'].toString());
      await _load();
      _snack('Çalışan çıkarıldı');
    } catch (e) {
      _snack(apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final meId = context.select((AuthCubit c) => c.state.user?.id);
    return Scaffold(
      // Mobilde "Davet et" kabuk appbar'inda; geniste (appbar yok) FAB.
      floatingActionButton: isWide(context)
          ? FloatingActionButton.extended(
              onPressed: _invite,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Davet et'),
            )
          : null,
      body: ShellAppBarActions(
        actions: () => [
          ShellAddAction(
              onPressed: _invite,
              tooltip: 'Davet et',
              icon: Icons.person_add_alt_1)
        ],
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline, color: p.danger, size: 40),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(_error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.ink2)),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                            onPressed: _load, child: const Text('Tekrar dene')),
                      ],
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
                          itemCount: _users.length + 1,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text(
                                  'EKİP ÜYELERİ'.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: p.ink3,
                                  ),
                                ),
                              );
                            }
                            final u = _users[i - 1];
                            final role = (u['role'] ?? '').toString();
                            final isOwner = role == 'owner';
                            final invited = u['invitation'] == true;
                            final active = u['is_active'] != false;
                            final isMe = u['id']?.toString() == meId;
                            final name =
                                (u['name'] ?? u['email'] ?? '').toString();
                            final email = (u['email'] ?? '').toString();
                            return Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.line),
                                boxShadow: p.shadowSm,
                              ),
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color:
                                          isOwner ? p.primary : p.primaryTint,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Text(
                                      _initials(name),
                                      style: TextStyle(
                                        color: isOwner
                                            ? Colors.white
                                            : p.primaryInk,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                name,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color: p.onSurface,
                                                ),
                                              ),
                                            ),
                                            if (isMe) ...[
                                              const SizedBox(width: 6),
                                              Text('(sen)',
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      color: p.ink3)),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          email,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 12.5, color: p.ink3),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            _tag(
                                              isOwner ? 'Sahip' : 'Çalışan',
                                              isOwner ? p.primaryInk : p.ink2,
                                              isOwner
                                                  ? p.primaryTint
                                                  : p.surfaceAlt,
                                            ),
                                            if (!active)
                                              _tag(
                                                  invited
                                                      ? 'Davet bekliyor'
                                                      : 'Bekliyor',
                                                  p.accentInk,
                                                  p.accentBg),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isOwner && !isMe)
                                    IconButton(
                                      tooltip:
                                          invited ? 'Daveti geri çek' : 'Çıkar',
                                      icon: Icon(Icons.remove_circle_outline,
                                          color: p.danger),
                                      onPressed: () => _remove(u),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }

  Widget _tag(String t, Color color, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
      );

  String _initials(String name) {
    if (name.trim().isEmpty) return '?';
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((e) => e[0])
        .join()
        .toUpperCase();
  }
}
