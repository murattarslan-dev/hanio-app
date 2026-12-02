import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/auth_repository.dart';
import '../../logic/auth_cubit.dart';
import '../../../../l10n/l10n.dart';

/// Acik oturumlar (cihazlar). Baska bir cihazin oturumu tek tek kapatilir.
/// "Bu cihazdan cik" yalniz bu oturumu kapatir (`/auth/logout` scope=current
/// + bu cihazin FID'i); "Tum cihazlardan cik" (onayli) hepsini kapatir.
class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  List<Map<String, dynamic>>? _list;
  String? _error;
  bool _loading = true;
  bool _loggingOut = false;
  bool _loggingOutAll = false;
  final Set<String> _revoking = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [silent]: veri varken spinner'a donmeden yeniler.
  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await sl<AuthRepository>().listSessions();
      if (!mounted) return;
      setState(() {
        _list = list;
        _error = null;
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

  Future<void> _revoke(Map<String, dynamic> s, String title) async {
    final id = s['id'].toString();
    if (_revoking.contains(id)) return;
    if (!await confirmAction(context,
        title: context.l10n.authSessionRevokeTitle,
        message: context.l10n.authSessionRevokeMessage(title),
        confirmLabel: context.l10n.authSessionRevokeButton)) {
      return;
    }
    if (!mounted) return;
    setState(() => _revoking.add(id));
    try {
      await sl<AuthRepository>().revokeSession(id);
      if (!mounted) return;
      _snack(context.l10n.authSessionRevoked);
      await _load(silent: true);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _revoking.remove(id));
    }
  }

  Future<void> _logoutAll() async {
    if (_loggingOut || _loggingOutAll) return;
    if (!await confirmAction(context,
        title: context.l10n.authLogoutAllTitle,
        message: context.l10n.authLogoutAllMessage,
        confirmLabel: context.l10n.authLogoutAllButton)) {
      return;
    }
    if (!mounted) return;
    setState(() => _loggingOutAll = true);
    await context.read<AuthCubit>().logout(allDevices: true);
    if (mounted) setState(() => _loggingOutAll = false);
  }

  /// Yalniz bu cihazin oturumu; diger cihazlar acik kalir.
  Future<void> _logoutCurrent() async {
    if (_loggingOut || _loggingOutAll) return;
    if (!await confirmAction(context,
        title: context.l10n.authLogoutCurrentTitle,
        message: context.l10n.authLogoutCurrentMessage,
        confirmLabel: context.l10n.authLogoutCurrentConfirm,
        destructive: false)) {
      return;
    }
    if (!mounted) return;
    setState(() => _loggingOut = true);
    await context.read<AuthCubit>().logout();
    if (mounted) setState(() => _loggingOut = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget body;
    if (_loading && _list == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null && _list == null) {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 80),
            HanioError(
                message: context.l10n.authSessionsLoadError(_error!),
                onRetry: _load),
          ],
        ),
      );
    } else {
      final list = _list ?? const [];
      body = RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
          itemCount: list.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
          itemBuilder: (context, i) => _tile(p, list[i]),
        ),
      );
    }
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(children: [
            Expanded(child: body),
            if (_list != null)
              HanioBottomBar(
                child: Row(children: [
                  Expanded(
                    child: HanioButton(context.l10n.authLogoutCurrentButton,
                        icon: Icons.logout,
                        tone: HanioTone.neutral,
                        expand: true,
                        loading: _loggingOut,
                        onPressed: _loggingOutAll ? null : _logoutCurrent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HanioButton(context.l10n.authLogoutAllButton,
                        icon: Icons.devices_other,
                        tone: HanioTone.neutral,
                        expand: true,
                        loading: _loggingOutAll,
                        onPressed: _loggingOut ? null : _logoutAll),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _tile(AppPalette p, Map<String, dynamic> s) {
    final current = s['current'] == true;
    final id = s['id'].toString();
    final title = (s['device_name'] ??
            s['device_os'] ??
            context.l10n.authSessionDeviceFallback)
        .toString();
    final last = dateTimeText(s['last_used_at']);
    final sub = [
      if ((s['os_version'] ?? '').toString().isNotEmpty)
        s['os_version'].toString(),
      if ((s['app_version'] ?? '').toString().isNotEmpty)
        'v${s['app_version']}',
      if ((s['ip_address'] ?? '').toString().isNotEmpty)
        s['ip_address'].toString(),
      if (last.isNotEmpty) context.l10n.authSessionLastUsed(last),
    ].join('  ·  ');
    final busy = _revoking.contains(id);
    return Material(
        type: MaterialType.transparency,
        child: ListTile(
          leading: Icon(current ? Icons.smartphone : Icons.devices_other,
              color: p.ink2),
          title: Row(
            children: [
              Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
              if (current) ...[
                const SizedBox(width: 8),
                HanioChip(context.l10n.authSessionThisDevice,
                    tone: HanioTone.teal),
              ],
            ],
          ),
          subtitle: sub.isEmpty ? null : Text(sub),
          // Bu cihazin oturumu alttaki "Bu cihazdan cik" ile kapatilir.
          trailing: current
              ? null
              : busy
                  ? const SizedBox(
                      width: 48,
                      child: Center(
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))))
                  : IconButton(
                      tooltip: context.l10n.authSessionRevokeButton,
                      icon: Icon(Icons.logout, color: p.danger),
                      onPressed: () => _revoke(s, title),
                    ),
        ));
  }
}
