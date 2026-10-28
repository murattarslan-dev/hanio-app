import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/hub_inset.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../data/notification_item.dart';
import '../data/notification_repository.dart';
import '../logic/notification_labels.dart';
import '../logic/notification_target.dart';
import '../logic/notifications_cubit.dart';
import '../logic/unread_badge_cubit.dart';
import '../notifications_module.dart';

/// Bildirim kutusu: yeniden eskiye, okunmamislar vurgulu. Kayda dokununca
/// okundu yapilir ve hedef (orn. teklif detayi) acilir.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final badge = context.read<UnreadBadgeCubit>();
    return BlocProvider(
      create: (_) =>
          NotificationsCubit(NotificationRepository(), onUnread: badge.set),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<NotificationsCubit>().load(),
        child: Builder(
          builder: (context) => Scaffold(
            body: isWide(context)
                ? const _WebView()
                : ShellAppBarActions(
                    actions: () => [
                      IconButton(
                        tooltip: 'Tümünü okundu işaretle',
                        onPressed: () => _markAll(context),
                        icon: const Icon(Icons.done_all),
                      ),
                      IconButton(
                        tooltip: 'Bildirim tercihleri',
                        onPressed: () => context.goNotificationPrefs(),
                        icon: const Icon(Icons.tune),
                      ),
                    ],
                    child: const _List(),
                  ),
          ),
        ),
      ),
    );
  }
}

Future<void> _markAll(BuildContext context) async {
  final cubit = context.read<NotificationsCubit>();
  if (cubit.state.unread == 0) return;
  final err = await cubit.markAllRead();
  if (err != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }
}

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text('Bildirimler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<NotificationsCubit, NotificationsState>(
            buildWhen: (a, b) => a.unread != b.unread,
            builder: (_, s) => Text(
                s.unread > 0 ? '· ${s.unread} okunmamış' : '',
                style: TextStyle(color: p.ink3, fontSize: 12)),
          ),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () => context.goNotificationPrefs(),
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Tercihler'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => _markAll(context),
            icon: const Icon(Icons.done_all, size: 18),
            label: const Text('Tümünü okundu işaretle'),
          ),
        ]),
      ),
      const Expanded(child: _List()),
    ]);
  }
}

class _List extends StatelessWidget {
  const _List();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final wide = isWide(context);
    final bottom = wide ? 24.0 : HubInset.of(context) + 16;
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, s) {
        if (s.status == NotificationsStatus.loading && s.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s.status == NotificationsStatus.error && s.items.isEmpty) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.error_outline, color: p.danger, size: 34),
              const SizedBox(height: 10),
              Text(s.error ?? 'Hata', style: TextStyle(color: p.ink2)),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => context.read<NotificationsCubit>().load(),
                  child: const Text('Tekrar dene')),
            ]),
          );
        }
        if (s.items.isEmpty) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.notifications_none, color: p.ink3, size: 40),
              const SizedBox(height: 10),
              Text('Henüz bildirim yok',
                  style: TextStyle(color: p.ink2, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                  'Teklif imzaları ve hafta içi 10:00 günlük rapor burada görünür.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink3, fontSize: 12.5)),
            ]),
          );
        }
        final now = DateTime.now();
        return RefreshIndicator(
          onRefresh: () => context.read<NotificationsCubit>().load(),
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
                context.read<NotificationsCubit>().loadMore();
              }
              return false;
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
              itemCount: s.items.length + (s.hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= s.items.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                        child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2))),
                  );
                }
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: _Tile(item: s.items[i], now: now),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.now});

  final NotificationItem item;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final unread = !item.isRead;
    final declined = item.kind == 'sign.declined';
    final report = item.kind == 'report.daily';
    final iconFg = declined ? p.danger : (report ? p.accentInk : p.primaryInk);
    final iconBg =
        declined ? p.dangerBg : (report ? p.accentBg : p.primaryTint);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: unread ? p.surface : p.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            context.read<NotificationsCubit>().markRead(item);
            context.openNotificationTarget(notificationTargetOf(item));
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: unread ? p.primary.withValues(alpha: 0.35) : p.line),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: iconBg, borderRadius: BorderRadius.circular(11)),
                child: Icon(notificationKindIcon(item.kind),
                    color: iconFg, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: p.onSurface,
                                  fontWeight: unread
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  fontSize: 14.5)),
                        ),
                        const SizedBox(width: 8),
                        Text(notificationTimeLabel(item.createdAt, now),
                            style: TextStyle(color: p.ink3, fontSize: 12)),
                      ]),
                      const SizedBox(height: 4),
                      Text(item.body,
                          style: TextStyle(
                              color: p.ink2, fontSize: 13.5, height: 1.35)),
                    ]),
              ),
              if (unread) ...[
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                          color: p.primary, shape: BoxShape.circle)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
