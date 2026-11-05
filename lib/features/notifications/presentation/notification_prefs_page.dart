import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/push/push_service.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/shell/hub_inset.dart';
import '../../../core/theme/app_theme.dart';
import '../data/notification_repository.dart';
import '../logic/notification_labels.dart';
import '../logic/notification_prefs_cubit.dart';

/// Tur bazli push tercihleri. Kapali tur bildirim kutusuna yine yazilir;
/// yalniz telefona/tarayiciya bildirim gitmez.
class NotificationPrefsPage extends StatelessWidget {
  const NotificationPrefsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationPrefsCubit(NotificationRepository()),
      child: const Scaffold(body: _Body()),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = isWide(context) ? 24.0 : HubInset.of(context) + 24;
    return BlocBuilder<NotificationPrefsCubit, NotificationPrefsState>(
      builder: (context, s) {
        if (s.loading) return const Center(child: CircularProgressIndicator());
        if (s.prefs.isEmpty) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s.error ?? 'Tercih bulunamadı',
                  style: TextStyle(color: p.ink2)),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () =>
                      context.read<NotificationPrefsCubit>().load(),
                  child: const Text('Tekrar dene')),
            ]),
          );
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
          children: [
            const _PermissionBanner(),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.line),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Anlık bildirimler',
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                              'Kapattığın türler telefona ya da tarayıcıya gönderilmez, bildirim kutusunda yine görünür.',
                              style: TextStyle(color: p.ink3, fontSize: 12.5)),
                        ),
                        const SizedBox(height: 6),
                        for (final pref in s.prefs)
                          SwitchListTile(
                            contentPadding: const EdgeInsets.only(right: 4),
                            value: pref.pushEnabled,
                            onChanged: s.saving.contains(pref.kind)
                                ? null
                                : (on) async {
                                    final err = await context
                                        .read<NotificationPrefsCubit>()
                                        .toggle(pref.kind, on);
                                    if (err != null && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                              SnackBar(content: Text(err)));
                                    }
                                  },
                            title: Text(notificationKindLabel(pref.kind),
                                style: TextStyle(
                                    color: p.onSurface,
                                    fontWeight: FontWeight.w600)),
                            subtitle: notificationKindHints[pref.kind] == null
                                ? null
                                : Text(notificationKindHints[pref.kind]!,
                                    style: TextStyle(
                                        color: p.ink3, fontSize: 12.5)),
                          ),
                      ]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Cihazin bildirim izni kapaliysa: anahtarlar acik gorunse de bildirim
/// gelmez. Uyari + "İzin ver" (sistem penceresi acilmazsa ayarlara yonlendirir).
class _PermissionBanner extends StatefulWidget {
  const _PermissionBanner();

  @override
  State<_PermissionBanner> createState() => _PermissionBannerState();
}

class _PermissionBannerState extends State<_PermissionBanner> {
  bool? _allowed;
  bool _busy = false;

  PushService? get _push =>
      sl.isRegistered<PushService>() ? sl<PushService>() : null;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final a = await _push?.notificationsAllowed();
    if (mounted) setState(() => _allowed = a);
  }

  Future<void> _ask() async {
    setState(() => _busy = true);
    final a = await _push?.requestNotificationPermission();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _allowed = a;
    });
    if (a != true) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'İzin verilmedi. Cihaz ya da tarayıcı ayarlarından Hanio için bildirimlere izin ver.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed != false) return const SizedBox.shrink();
    final p = context.palette;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            color: p.accentBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            Icon(Icons.notifications_off_outlined, color: p.accentInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                  'Bu cihazda bildirim izni kapalı. Aşağıdaki tercihler açık olsa da telefona/tarayıcıya bildirim gelmez.',
                  style: TextStyle(color: p.accentInk, height: 1.35)),
            ),
            const SizedBox(width: 8),
            TextButton(
                onPressed: _busy ? null : _ask, child: const Text('İzin ver')),
          ]),
        ),
      ),
    );
  }
}
