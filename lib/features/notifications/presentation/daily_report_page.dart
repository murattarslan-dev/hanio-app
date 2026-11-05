import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/shell/hub_inset.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../orders/orders_module.dart';
import '../../payments/payments_module.dart';
import '../../stock/stock_module.dart';
import '../../visits/visits_module.dart';
import '../data/daily_report.dart';
import '../data/notification_repository.dart';
import '../logic/daily_report_cubit.dart';
import '../logic/notification_labels.dart';
import '../logic/unread_badge_cubit.dart';
import '../notifications_module.dart';

/// Gunluk rapor (bildirim kaydinin data'si): kurlar, bugunku ziyaretler,
/// vadesi gelip odenmemis taksitler, vadesi gelen cek/senetler, odeme sozleri, SKT.
class DailyReportPage extends StatelessWidget {
  const DailyReportPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final badge = context.read<UnreadBadgeCubit>();
    return BlocProvider(
      create: (_) =>
          DailyReportCubit(NotificationRepository(), id, onUnread: badge.set),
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
    return BlocBuilder<DailyReportCubit, DailyReportState>(
      builder: (context, s) {
        if (s.loading) return const Center(child: CircularProgressIndicator());
        final item = s.item;
        if (item == null) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.error_outline, color: p.danger, size: 34),
              const SizedBox(height: 10),
              Text(s.error ?? 'Rapor bulunamadı',
                  style: TextStyle(color: p.ink2)),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => context.read<DailyReportCubit>().load(),
                  child: const Text('Tekrar dene')),
              TextButton(
                  onPressed: () => context.goNotifications(),
                  child: const Text('Bildirimlere dön')),
            ]),
          );
        }
        final r = s.report!;
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(item.title,
                          style: TextStyle(
                              color: p.onSurface,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                              letterSpacing: -0.3)),
                      const SizedBox(height: 4),
                      Text(
                          'Gönderildi: ${notificationTimeLabel(item.createdAt, DateTime.now())}',
                          style: TextStyle(color: p.ink3, fontSize: 12.5)),
                      const SizedBox(height: 16),
                      _RatesCard(rates: r.rates),
                      const SizedBox(height: 14),
                      _VisitsCard(report: r),
                      const SizedBox(height: 14),
                      _PaymentsCard(report: r),
                      const SizedBox(height: 14),
                      _ChecksCard(report: r),
                      const SizedBox(height: 14),
                      _PromisesCard(report: r),
                      if (r.expiringCount > 0) ...[
                        const SizedBox(height: 14),
                        _ExpiringCard(report: r),
                      ],
                    ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(
      {required this.icon,
      required this.title,
      this.trailing,
      required this.children});

  final IconData icon;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: p.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    color: p.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 15)),
          ),
          if (trailing != null) trailing!,
        ]),
        const SizedBox(height: 8),
        ...children,
      ]),
    );
  }
}

Widget _empty(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text,
          style: TextStyle(color: context.palette.ink3, fontSize: 13.5)),
    );

Widget _more(BuildContext context, String text, VoidCallback onTap) => Align(
      alignment: Alignment.centerLeft,
      child: TextButton(onPressed: onTap, child: Text(text)),
    );

String _date(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

class _RatesCard extends StatelessWidget {
  const _RatesCard({required this.rates});

  final List<ReportRate> rates;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _Card(
      icon: Icons.currency_exchange,
      title: 'Döviz kurları',
      children: [
        if (rates.isEmpty) _empty(context, 'Kur bilgisi alınamadı'),
        if (rates.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              for (final r in rates)
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${r.currency}/TRY',
                            style: TextStyle(
                                color: p.ink3,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(money(r.rate),
                            style: TextStyle(
                                color: p.onSurface,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                        if (r.date != null)
                          Text(_date(r.date),
                              style: TextStyle(color: p.ink3, fontSize: 11.5)),
                      ]),
                ),
            ]),
          ),
      ],
    );
  }
}

class _VisitsCard extends StatelessWidget {
  const _VisitsCard({required this.report});

  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = report;
    return _Card(
      icon: Icons.place_outlined,
      title: 'Bugünün ziyaretleri',
      trailing: r.visitsTotal == 0
          ? null
          : Text('${r.visitsDone}/${r.visitsTotal} yapıldı',
              style: TextStyle(color: p.ink3, fontSize: 12.5)),
      children: [
        if (r.visits.isEmpty) _empty(context, 'Bugün planlı ziyaret yok'),
        for (final v in r.visits)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: v.id.isEmpty ? null : () => context.goVisitDetail(v.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                SizedBox(
                  width: 48,
                  child: Text(v.time,
                      style: TextStyle(
                          color: p.onSurface, fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.customer.isEmpty ? 'Ziyaret' : v.customer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        if (v.user.isNotEmpty)
                          Text(v.user,
                              style: TextStyle(color: p.ink3, fontSize: 12.5)),
                      ]),
                ),
                if (v.done)
                  Icon(Icons.check_circle, size: 18, color: p.primary),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 18, color: p.ink3),
              ]),
            ),
          ),
        if (r.moreVisits || r.visits.isNotEmpty)
          _more(
              context,
              r.moreVisits
                  ? 'Tüm ziyaretler (${r.visitsTotal})'
                  : 'Ziyaretlere git',
              () => context.goVisits()),
      ],
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.report});

  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = report;
    return _Card(
      icon: Icons.payments_outlined,
      title: 'Vadesi gelen ödemeler',
      trailing: r.dueCount == 0
          ? null
          : Text(money(r.dueAmount, currency: 'TRY'),
              style: TextStyle(
                  color: p.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 14)),
      children: [
        if (r.dueCount == 0)
          _empty(context, 'Vadesi gelmiş ödenmemiş ödeme yok'),
        if (r.dueCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
                r.overdueCount > 0
                    ? '${r.dueCount} taksit · ${r.overdueCount} tanesi gecikmiş'
                    : '${r.dueCount} taksitin vadesi bugün',
                style: TextStyle(
                    color: r.overdueCount > 0 ? p.danger : p.ink3,
                    fontSize: 12.5)),
          ),
        for (final pay in r.payments)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: pay.orderId.isEmpty
                ? null
                : () => context.goOrderDetail(pay.orderId),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            [pay.code, pay.customer]
                                .where((s) => s.isNotEmpty)
                                .join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        Text(
                            pay.overdue
                                ? 'Vade ${_date(pay.dueDate)} · gecikmiş'
                                : 'Vade bugün',
                            style: TextStyle(
                                color: pay.overdue ? p.danger : p.ink3,
                                fontSize: 12.5)),
                      ]),
                ),
                Text(money(pay.amount, currency: 'TRY'),
                    style: TextStyle(
                        color: pay.overdue ? p.danger : p.onSurface,
                        fontWeight: FontWeight.w700)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 18, color: p.ink3),
              ]),
            ),
          ),
        if (r.morePayments)
          // Vadesi gelen tum acik taksitler tahsilat takibinde (musteri bazli).
          _more(context, 'Tüm vadesi gelenler (tahsilat takibi)',
              () => context.goCollections()),
      ],
    );
  }
}

class _ChecksCard extends StatelessWidget {
  const _ChecksCard({required this.report});

  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = report;
    return _Card(
      icon: Icons.receipt_outlined,
      title: 'Vadesi gelen çek/senetler',
      trailing: r.checksDueCount == 0
          ? null
          : Text(money(r.checksDueAmount, currency: 'TRY'),
              style: TextStyle(
                  color: p.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 14)),
      children: [
        if (r.checks.isEmpty) _empty(context, 'Vadesi gelen çek/senet yok'),
        for (final c in r.checks)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: c.id.isEmpty ? null : () => context.goCheckDetail(c.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            [
                              '${c.kind == 'promissory_note' ? 'Senet' : 'Çek'}${c.no.isEmpty ? '' : ' ${c.no}'}',
                              c.customer
                            ].where((s) => s.isNotEmpty).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        Text(
                            'Vade ${_date(c.dueDate)}${c.status == 'deposited' ? ' · bankada tahsilde' : ' · portföyde'}',
                            style: TextStyle(color: p.ink3, fontSize: 12.5)),
                      ]),
                ),
                Text(money(c.amount, currency: 'TRY'),
                    style: TextStyle(
                        color: p.onSurface, fontWeight: FontWeight.w700)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 18, color: p.ink3),
              ]),
            ),
          ),
        if (r.checks.isNotEmpty)
          _more(
              context,
              r.moreChecks
                  ? 'Tüm çek/senetler (${r.checksDueCount})'
                  : 'Portföye git',
              () => context.goChecks()),
      ],
    );
  }
}

class _PromisesCard extends StatelessWidget {
  const _PromisesCard({required this.report});

  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = report;
    return _Card(
      icon: Icons.handshake_outlined,
      title: 'Ödeme sözleri',
      children: [
        if (r.promises.isEmpty) _empty(context, 'Bugün için ödeme sözü yok'),
        for (final pr in r.promises)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.goCollections(),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(pr.customer.isEmpty ? 'Müşteri' : pr.customer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        Text(
                            [
                              pr.late
                                  ? 'Söz geçti (${_date(pr.date)})'
                                  : 'Söz bugün',
                              pr.user,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: TextStyle(
                                color: pr.late ? p.danger : p.ink3,
                                fontSize: 12.5)),
                      ]),
                ),
                Text(money(pr.amount, currency: 'TRY'),
                    style: TextStyle(
                        color: pr.late ? p.danger : p.onSurface,
                        fontWeight: FontWeight.w700)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 18, color: p.ink3),
              ]),
            ),
          ),
        if (r.promises.isNotEmpty)
          _more(
              context, 'Tahsilat takibine git', () => context.goCollections()),
      ],
    );
  }
}

class _ExpiringCard extends StatelessWidget {
  const _ExpiringCard({required this.report});

  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = report;
    return _Card(
      icon: Icons.event_busy_outlined,
      title: 'SKT yaklaşan stok',
      trailing: Text(
          r.expiredCount > 0
              ? '${r.expiringCount} · ${r.expiredCount} geçmiş'
              : '${r.expiringCount}',
          style: TextStyle(
              color: r.expiredCount > 0 ? p.danger : p.onSurface,
              fontWeight: FontWeight.w800,
              fontSize: 14)),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
              '30 gün içinde son kullanma tarihi dolan parti ve seriler',
              style: TextStyle(color: p.ink3, fontSize: 12.5)),
        ),
        for (final x in r.expiring)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.goStockExpiring(),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x.product,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        Text(
                            [
                              x.warehouse,
                              if (x.lotNo.isNotEmpty) 'Lot ${x.lotNo}',
                              if (x.serialNo.isNotEmpty) 'Seri ${x.serialNo}',
                            ].join(' · '),
                            style: TextStyle(color: p.ink3, fontSize: 12.5)),
                        if (x.expiry != null) ...[
                          const SizedBox(height: 4),
                          ExpiryChip(x.expiry!),
                        ],
                      ]),
                ),
                const SizedBox(width: 8),
                Text('${qty(x.quantity)} ${x.unit}',
                    style: TextStyle(
                        color: p.onSurface, fontWeight: FontWeight.w700)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 18, color: p.ink3),
              ]),
            ),
          ),
        _more(context, 'Tüm SKT listesi', () => context.goStockExpiring()),
      ],
    );
  }
}
