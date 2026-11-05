import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../auth/data/auth_repository.dart';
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
  final Set<String> _busy = {}; // islem suren satirlar (id)

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [silent]: liste varken spinner'a donmeden yeniler (aksiyon sonrasi).
  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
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
      if (silent && _users.isNotEmpty) {
        setState(() => _loading = false);
        _snack('Liste yenilenemedi: ${apiErrorMessage(e)}');
        return;
      }
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Davet diyalogu: dogrulama ve istek diyalog icinde; yalniz basarida
  /// kapanir, hata diyalogda gorunur (girilen bilgi kaybolmaz).
  Future<void> _invite() async {
    final nameC = TextEditingController();
    final emailC = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? error;
    bool busy = false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final p = ctx.palette;
        Future<void> submit() async {
          if (busy || !(formKey.currentState?.validate() ?? false)) return;
          setD(() {
            busy = true;
            error = null;
          });
          try {
            await _repo.inviteUser(
                name: nameC.text.trim(), email: emailC.text.trim());
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (e) {
            if (ctx.mounted) {
              setD(() {
                busy = false;
                error = apiErrorMessage(e);
              });
            }
          }
        }

        Future<void> cancel() async {
          final dirty =
              nameC.text.trim().isNotEmpty || emailC.text.trim().isNotEmpty;
          if (dirty && !await confirmDiscardChanges(ctx)) return;
          if (ctx.mounted) Navigator.pop(ctx, false);
        }

        return AlertDialog(
          title: const Text('Çalışan davet et'),
          content: SizedBox(
            width: 380,
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                    controller: nameC,
                    enabled: !busy,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    maxLength: 120,
                    validator: (v) =>
                        requiredText(v, message: 'Ad soyad zorunlu'),
                    decoration: const InputDecoration(
                        labelText: 'Ad Soyad', counterText: '')),
                const SizedBox(height: 12),
                TextFormField(
                    controller: emailC,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => submit(),
                    validator: (v) => emailText(v, required: true),
                    decoration: const InputDecoration(labelText: 'E-posta')),
                const SizedBox(height: 8),
                Text(
                    'Davet e-postası ve giriş kodu gönderilir. Kişi kodla ilk girişini yapınca ekibe katılır.',
                    style: TextStyle(fontSize: 12, color: p.ink3)),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: p.danger,
                          fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : cancel, child: const Text('Vazgeç')),
            FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: p.onPrimary))
                    : const Text('Davet et')),
          ],
        );
      }),
    );
    nameC.dispose();
    emailC.dispose();
    if (ok != true || !mounted) return;
    _snack('Davet gönderildi');
    await _load(silent: true);
  }

  /// Bekleyen davetin kodunu yeniden gonderir. API'de ayri bir uc yok:
  /// `request-otp` bekleyen davet icin davet kodunu yeniler ve e-postalar.
  Future<void> _resendInvite(Map<String, dynamic> u) async {
    final id = '${u['id']}';
    final email = (u['email'] ?? '').toString();
    if (email.isEmpty || _busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await sl<AuthRepository>().requestOtp(email);
      if (mounted) _snack('Davet kodu $email adresine yeniden gönderildi');
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _remove(Map<String, dynamic> u) async {
    final invited = u['invitation'] == true;
    final id = '${u['id']}';
    if (_busy.contains(id)) return;
    final ok = await confirmAction(
      context,
      title: invited ? 'Davet geri çekilsin mi?' : 'Çalışan çıkarılsın mı?',
      message: invited
          ? '${u['email']} için gönderilen davet geri çekilecek; davet kodu geçersiz olur.'
          : '${u['name'] ?? u['email']} şirketten çıkarılacak ve erişimi kesilecek.',
      confirmLabel: invited ? 'Daveti geri çek' : 'Çalışanı çıkar',
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(id));
    try {
      if (invited) {
        await _repo.revokeInvitation(id);
        if (mounted) _snack('Davet geri çekildi');
      } else {
        await _repo.removeUser(id);
        if (mounted) _snack('Çalışan çıkarıldı');
      }
      if (mounted) await _load(silent: true);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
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
                ? RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 80, 24, 116),
                      children: [HanioError(message: _error, onRetry: _load)],
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: RefreshIndicator(
                        onRefresh: () => _load(silent: true),
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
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
                                            ? p.onPrimary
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
                                  if (_busy.contains('${u['id']}'))
                                    const SizedBox(
                                        width: 48,
                                        child: Center(
                                            child: SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                        strokeWidth: 2))))
                                  else ...[
                                    if (invited)
                                      IconButton(
                                        tooltip: 'Daveti yeniden gönder',
                                        icon: Icon(Icons.forward_to_inbox,
                                            color: p.primary),
                                        onPressed: () => _resendInvite(u),
                                      ),
                                    if (!isOwner && !isMe)
                                      IconButton(
                                        tooltip: invited
                                            ? 'Daveti geri çek'
                                            : 'Çalışanı çıkar',
                                        icon: Icon(Icons.remove_circle_outline,
                                            color: p.danger),
                                        onPressed: () => _remove(u),
                                      ),
                                  ],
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
    return trUpper(
        name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0]).join());
  }
}
