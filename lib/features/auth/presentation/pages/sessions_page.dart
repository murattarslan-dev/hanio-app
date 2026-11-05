import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/auth_repository.dart';
import '../../logic/auth_cubit.dart';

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
        title: 'Oturum kapatılsın mı?',
        message:
            '$title cihazındaki oturum kapanır; o cihazda yeniden giriş yapmak gerekir.',
        confirmLabel: 'Oturumu kapat')) {
      return;
    }
    if (!mounted) return;
    setState(() => _revoking.add(id));
    try {
      await sl<AuthRepository>().revokeSession(id);
      if (!mounted) return;
      _snack('Oturum kapatıldı');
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
        title: 'Tüm cihazlardan çıkılsın mı?',
        message:
            'Bu cihaz dahil açık olan tüm oturumlar kapanır ve bildirimler durur. '
            'Her cihazda yeniden giriş yapman gerekir.',
        confirmLabel: 'Tüm cihazlardan çık')) {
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
        title: 'Bu cihazdan çıkılsın mı?',
        message: 'Bu cihazdaki oturum kapanır ve bu cihaza bildirim gelmez. '
            'Diğer cihazlardaki oturumların açık kalır.',
        confirmLabel: 'Çıkış yap',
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
                message: 'Oturumlar yüklenemedi. $_error', onRetry: _load),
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
                    child: HanioButton('Bu cihazdan çık',
                        icon: Icons.logout,
                        tone: HanioTone.neutral,
                        expand: true,
                        loading: _loggingOut,
                        onPressed: _loggingOutAll ? null : _logoutCurrent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HanioButton('Tüm cihazlardan çık',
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
    final title = (s['device_name'] ?? s['device_os'] ?? 'Cihaz').toString();
    final last = dateTimeText(s['last_used_at']);
    final sub = [
      if ((s['os_version'] ?? '').toString().isNotEmpty)
        s['os_version'].toString(),
      if ((s['app_version'] ?? '').toString().isNotEmpty)
        'v${s['app_version']}',
      if ((s['ip_address'] ?? '').toString().isNotEmpty)
        s['ip_address'].toString(),
      if (last.isNotEmpty) 'Son kullanım: $last',
    ].join('  ·  ');
    final busy = _revoking.contains(id);
    return ListTile(
      leading:
          Icon(current ? Icons.smartphone : Icons.devices_other, color: p.ink2),
      title: Row(
        children: [
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
          if (current) ...[
            const SizedBox(width: 8),
            const HanioChip('Bu cihaz', tone: HanioTone.teal),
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
                          child: CircularProgressIndicator(strokeWidth: 2))))
              : IconButton(
                  tooltip: 'Oturumu kapat',
                  icon: Icon(Icons.logout, color: p.danger),
                  onPressed: () => _revoke(s, title),
                ),
    );
  }
}
