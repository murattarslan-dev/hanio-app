import 'package:material_ui/material_ui.dart';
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
import '../../../l10n/l10n.dart';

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
        _snack(context.l10n.settingsTeamRefreshError(apiErrorMessage(e)));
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
          title: Text(context.l10n.settingsTeamInviteTitle),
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
                    validator: (v) => requiredText(v,
                        message: context.l10n.settingsTeamNameRequired),
                    decoration: InputDecoration(
                        labelText: context.l10n.settingsFieldFullName,
                        counterText: '')),
                const SizedBox(height: 12),
                TextFormField(
                    controller: emailC,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => submit(),
                    validator: (v) => emailText(v, required: true),
                    decoration: InputDecoration(
                        labelText: context.l10n.settingsFieldEmail)),
                const SizedBox(height: 8),
                Text(context.l10n.settingsTeamInviteHint,
                    style: context.type.caption),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!,
                      style: context.type.label.copyWith(
                          color: p.danger, fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : cancel,
                child: Text(context.l10n.commonCancelForm)),
            FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: p.onPrimary))
                    : Text(context.l10n.settingsTeamInvite)),
          ],
        );
      }),
    );
    nameC.dispose();
    emailC.dispose();
    if (ok != true || !mounted) return;
    _snack(context.l10n.settingsTeamInviteSent);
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
      if (mounted) _snack(context.l10n.settingsTeamInviteResent(email));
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
      title: invited
          ? context.l10n.settingsTeamRevokeTitle
          : context.l10n.settingsTeamRemoveTitle,
      message: invited
          ? context.l10n.settingsTeamRevokeMessage('${u['email']}')
          : context.l10n
              .settingsTeamRemoveMessage('${u['name'] ?? u['email']}'),
      confirmLabel: invited
          ? context.l10n.settingsTeamRevoke
          : context.l10n.settingsTeamRemove,
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(id));
    try {
      if (invited) {
        await _repo.revokeInvitation(id);
        if (mounted) _snack(context.l10n.settingsTeamRevoked);
      } else {
        await _repo.removeUser(id);
        if (mounted) _snack(context.l10n.settingsTeamRemoved);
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
              label: Text(context.l10n.settingsTeamInvite),
            )
          : null,
      body: ShellAppBarActions(
        actions: () => [
          ShellAddAction(
              onPressed: _invite,
              tooltip: context.l10n.settingsTeamInvite,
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
                                  context.l10n.settingsTeamMembers
                                      .toUpperCase(),
                                  style: context.type.caption.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6),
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
                                      style: context.type.title.copyWith(
                                          color: isOwner
                                              ? p.onPrimary
                                              : p.primaryInk),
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
                                                style: context.type.title,
                                              ),
                                            ),
                                            if (isMe) ...[
                                              const SizedBox(width: 6),
                                              Text(context.l10n.settingsTeamYou,
                                                  style: context.type.caption),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          email,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.type.label.copyWith(
                                              fontWeight: FontWeight.w400,
                                              color: p.ink3),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            _tag(
                                              isOwner
                                                  ? context.l10n
                                                      .settingsTeamRoleOwner
                                                  : context.l10n
                                                      .settingsRoleEmployee,
                                              isOwner ? p.primaryInk : p.ink2,
                                              isOwner
                                                  ? p.primaryTint
                                                  : p.surfaceAlt,
                                            ),
                                            if (!active)
                                              _tag(
                                                  invited
                                                      ? context.l10n
                                                          .settingsTeamInvitePending
                                                      : context.l10n
                                                          .settingsTeamPending,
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
                                        tooltip: context
                                            .l10n.settingsTeamResendInvite,
                                        icon: Icon(Icons.forward_to_inbox,
                                            color: p.primary),
                                        onPressed: () => _resendInvite(u),
                                      ),
                                    if (!isOwner && !isMe)
                                      IconButton(
                                        tooltip: invited
                                            ? context.l10n.settingsTeamRevoke
                                            : context.l10n.settingsTeamRemove,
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
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, color: color)),
      );

  String _initials(String name) {
    if (name.trim().isEmpty) return '?';
    return trUpper(
        name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0]).join());
  }
}
