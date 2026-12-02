import 'package:material_ui/material_ui.dart';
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
import '../../../l10n/l10n.dart';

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
              Text(s.error ?? context.l10n.notificationsReportNotFound,
                  style: TextStyle(color: p.ink2)),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => context.read<DailyReportCubit>().load(),
                  child: Text(context.l10n.commonRetry)),
              TextButton(
                  onPressed: () => context.goNotifications(),
                  child: Text(context.l10n.notificationsBackToList)),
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
                          style:
                              context.type.kpi.copyWith(letterSpacing: -0.3)),
                      const SizedBox(height: 4),
                      Text(
                          context.l10n.notificationsReportSentAt(
                              notificationTimeLabel(
                                  item.createdAt, DateTime.now())),
                          style: context.type.label.copyWith(
                              fontWeight: FontWeight.w400, color: p.ink3)),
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
            child: Text(title, style: context.type.title),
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
          style: context.type.bodySm.copyWith(color: context.palette.ink3)),
    );

Widget _more(BuildContext context, String text, VoidCallback onTap) => Align(
      alignment: Alignment.centerLeft,
      child: TextButton(onPressed: onTap, child: Text(text)),
    );

String _date(DateTime? d) => d == null ? '' : dayText(d);

class _RatesCard extends StatelessWidget {
  const _RatesCard({required this.rates});

  final List<ReportRate> rates;

  @override
  Widget build(BuildContext context) {
    return _Card(
      icon: Icons.currency_exchange,
      title: context.l10n.notificationsReportRatesTitle,
      children: [
        if (rates.isEmpty)
          _empty(context, context.l10n.notificationsReportRatesEmpty),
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
                            style: context.type.caption
                                .copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(money(r.rate, currency: 'TRY'),
                              maxLines: 1, style: context.type.kpi),
                        ),
                        if (r.date != null)
                          Text(_date(r.date), style: context.type.caption),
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
      title: context.l10n.notificationsReportVisitsTitle,
      trailing: r.visitsTotal == 0
          ? null
          : Text(
              context.l10n
                  .notificationsReportVisitsDone(r.visitsDone, r.visitsTotal),
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
      children: [
        if (r.visits.isEmpty)
          _empty(context, context.l10n.notificationsReportVisitsEmpty),
        for (final v in r.visits)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: v.id.isEmpty ? null : () => context.goVisitDetail(v.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                SizedBox(
                  width: 52,
                  child: Text(
                      v.endTime.isEmpty ? v.time : '${v.time}\n${v.endTime}',
                      style: TextStyle(
                          color: p.onSurface, fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            v.customer.isEmpty
                                ? context.l10n.notificationsReportVisitFallback
                                : v.customer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        if (v.user.isNotEmpty)
                          Text(v.user,
                              style: context.type.label.copyWith(
                                  fontWeight: FontWeight.w400, color: p.ink3)),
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
                  ? context.l10n.notificationsReportAllVisits(r.visitsTotal)
                  : context.l10n.notificationsReportGoVisits,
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
      title: context.l10n.notificationsReportPaymentsTitle,
      trailing: r.dueCount == 0
          ? null
          : Text(money(r.dueAmount, currency: 'TRY'),
              style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
      children: [
        if (r.dueCount == 0)
          _empty(context, context.l10n.notificationsReportPaymentsEmpty),
        if (r.dueCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
                r.overdueCount > 0
                    ? context.l10n.notificationsReportDueWithOverdue(
                        r.dueCount, r.overdueCount)
                    : context.l10n.notificationsReportDueToday(r.dueCount),
                style: context.type.label.copyWith(
                    fontWeight: FontWeight.w400,
                    color: r.overdueCount > 0 ? p.danger : p.ink3)),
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
                                ? context.l10n
                                    .notificationsReportPaymentOverdue(
                                        _date(pay.dueDate))
                                : context.l10n.notificationsReportDueTodayShort,
                            style: context.type.label.copyWith(
                                fontWeight: FontWeight.w400,
                                color: pay.overdue ? p.danger : p.ink3)),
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
          _more(context, context.l10n.notificationsReportAllDue,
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
      title: context.l10n.notificationsReportChecksTitle,
      trailing: r.checksDueCount == 0
          ? null
          : Text(money(r.checksDueAmount, currency: 'TRY'),
              style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
      children: [
        if (r.checks.isEmpty)
          _empty(context, context.l10n.notificationsReportChecksEmpty),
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
                              '${c.kind == 'promissory_note' ? context.l10n.notificationsReportNote : context.l10n.notificationsReportCheck}${c.no.isEmpty ? '' : ' ${c.no}'}',
                              c.customer
                            ].where((s) => s.isNotEmpty).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        Text(
                            c.status == 'deposited'
                                ? context.l10n
                                    .notificationsReportCheckDeposited(
                                        _date(c.dueDate))
                                : context.l10n
                                    .notificationsReportCheckInPortfolio(
                                        _date(c.dueDate)),
                            style: context.type.label.copyWith(
                                fontWeight: FontWeight.w400, color: p.ink3)),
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
                  ? context.l10n.notificationsReportAllChecks(r.checksDueCount)
                  : context.l10n.notificationsReportGoPortfolio,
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
      title: context.l10n.notificationsReportPromisesTitle,
      children: [
        if (r.promises.isEmpty)
          _empty(context, context.l10n.notificationsReportPromisesEmpty),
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
                        Text(
                            pr.customer.isEmpty
                                ? context
                                    .l10n.notificationsReportCustomerFallback
                                : pr.customer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.onSurface,
                                fontWeight: FontWeight.w600)),
                        Text(
                            [
                              pr.late
                                  ? context.l10n.notificationsReportPromiseLate(
                                      _date(pr.date))
                                  : context
                                      .l10n.notificationsReportPromiseToday,
                              pr.user,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: context.type.label.copyWith(
                                fontWeight: FontWeight.w400,
                                color: pr.late ? p.danger : p.ink3)),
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
          _more(context, context.l10n.notificationsReportGoCollections,
              () => context.goCollections()),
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
      title: context.l10n.notificationsReportExpiringTitle,
      trailing: Text(
          r.expiredCount > 0
              ? context.l10n.notificationsReportExpiringWithExpired(
                  r.expiringCount, r.expiredCount)
              : '${r.expiringCount}',
          style: context.type.body.copyWith(
              color: r.expiredCount > 0 ? p.danger : p.onSurface,
              fontWeight: FontWeight.w800)),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(context.l10n.notificationsReportExpiringHint,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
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
                              if (x.lotNo.isNotEmpty)
                                context.l10n.notificationsReportLot(x.lotNo),
                              if (x.serialNo.isNotEmpty)
                                context.l10n
                                    .notificationsReportSerial(x.serialNo),
                            ].join(' · '),
                            style: context.type.label.copyWith(
                                fontWeight: FontWeight.w400, color: p.ink3)),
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
        _more(context, context.l10n.notificationsReportAllExpiring,
            () => context.goStockExpiring()),
      ],
    );
  }
}
