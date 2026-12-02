import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../l10n/l10n.dart';
import '../../../../orders/orders_module.dart';
import '../../../../settings/settings_module.dart';
import '../../../logic/kpi_format.dart';
import '../../../logic/kpi_layout.dart';
import 'kpi_card_parts.dart';
import 'kpi_def.dart';
import 'kpi_visuals.dart';

/// Satis + imza/hak kartlari.
List<KpiDef> salesKpis() => [
      KpiDef(
        id: 'sales.revenue',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesRevenueTitle,
        description: (l) => l.dashboardKpiSalesRevenueDesc,
        icon: Icons.trending_up,
        sizes: const [KpiSize.w, KpiSize.s, KpiSize.l],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => kStatBody(c, s, d, fmt: moneyShort),
      ),
      KpiDef(
        id: 'sales.trend',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesTrendTitle,
        description: (l) => l.dashboardKpiSalesTrendDesc,
        icon: Icons.show_chart,
        sizes: const [KpiSize.l, KpiSize.w],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          // Kovalar donem ici birikimli cizilir: egri donem toplamina ulasir.
          final rev = cumulative(kdl(d['revenue']));
          final col = cumulative(kdl(d['collected']));
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s == KpiSize.l) ...[
                  kMiniRow([
                    KpiMini(
                        label: c.l10n.dashboardKpiRevenue,
                        value: moneyShort(rev.isEmpty ? 0 : rev.last),
                        color: p.primary),
                    KpiMini(
                        label: c.l10n.dashboardKpiCollection,
                        value: moneyShort(col.isEmpty ? 0 : col.last),
                        color: p.accentInk),
                  ]),
                  const SizedBox(height: 10),
                ] else
                  Wrap(spacing: 10, children: [
                    Text('● ${c.l10n.dashboardKpiRevenue}',
                        style: c.type.micro.copyWith(
                            fontWeight: FontWeight.w700, color: p.primary)),
                    Text('● ${c.l10n.dashboardKpiCollection}',
                        style: c.type.micro.copyWith(
                            fontWeight: FontWeight.w700, color: p.accentInk)),
                  ]),
                Expanded(
                  child: KpiLineChart(
                      series: [(rev, p.primary), (col, p.accent)],
                      labels: ksl(d['labels'])),
                ),
              ]);
        },
      ),
      KpiDef(
        id: 'sales.payment_status',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesPaymentStatusTitle,
        description: (l) => l.dashboardKpiSalesPaymentStatusDesc,
        icon: Icons.payments_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          final rows = [
            (c.l10n.dashboardKpiPaid, d.m('paid'), p.primary),
            (c.l10n.dashboardKpiPartial, d.m('partial'), p.accent),
            (c.l10n.dashboardKpiUnpaid, d.m('unpaid'), p.danger),
          ];
          if (s == KpiSize.l) {
            return kDonutLegend(
                c,
                s,
                [
                  for (final r in rows)
                    (
                      r.$1,
                      kd(r.$2['amount']),
                      '${ki(r.$2['count'])} · ${moneyShort(kd(r.$2['amount']))}',
                      r.$3
                    ),
                ],
                center: kCenter(
                    c,
                    '${rows.fold<int>(0, (a, r) => a + ki(r.$2['count']))}',
                    c.l10n.dashboardKpiCenterOrders));
          }
          return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            KpiStackBar(
                parts: [for (final r in rows) (kd(r.$2['amount']), r.$3)]),
            const SizedBox(height: 8),
            for (final r in rows)
              KpiLegendRow(
                  dense: true,
                  color: r.$3,
                  label: '${r.$1} (${ki(r.$2['count'])})',
                  value: moneyShort(kd(r.$2['amount']))),
          ]);
        },
      ),
      KpiDef(
        id: 'sales.open_quotes',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesOpenQuotesTitle,
        description: (l) => l.dashboardKpiSalesOpenQuotesDesc,
        icon: Icons.request_quote_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => kBigBody(c,
            value: '${d.i('count')}',
            caption: c.l10n
                .dashboardKpiOpenQuotesCaption(moneyShort(d.d('amount')))),
      ),
      KpiDef(
        id: 'sales.conversion',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesConversionTitle,
        description: (l) => l.dashboardKpiSalesConversionDesc,
        icon: Icons.published_with_changes,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          final ring = KpiRing(
            fraction: d.d('rate'),
            color: p.primary,
            stroke: 9,
            center: Text(pct(d.d('rate')), style: c.type.subtitle),
          );
          if (s == KpiSize.s) {
            return kRingSmall(
                c,
                ring,
                c.l10n.dashboardKpiConversionSmall(
                    d.i('confirmed'), d.i('created')));
          }
          return Row(children: [
            ring,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KpiMini(
                        label: c.l10n.dashboardKpiQuotesOpened,
                        value: '${d.i('created')}'),
                    const SizedBox(height: 8),
                    KpiMini(
                        label: c.l10n.dashboardKpiQuotesConverted,
                        value: '${d.i('confirmed')}',
                        color: p.primary),
                  ]),
            ),
          ]);
        },
      ),
      KpiDef(
        id: 'sales.avg_order',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesAvgOrderTitle,
        description: (l) => l.dashboardKpiSalesAvgOrderDesc,
        icon: Icons.calculate_outlined,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              KpiValue(
                  value: moneyShort(d.d('value')),
                  delta: pctDelta(d.d('value'), d.d('prev'))),
              const SizedBox(height: 6),
              Text(
                  c.l10n.dashboardKpiAvgOrderCaption(
                      d.i('count'), periodLabel(d.period).toLowerCase()),
                  style: c.type.caption.copyWith(color: c.palette.ink2)),
            ]),
      ),
      KpiDef(
        id: 'sales.top_products',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesTopProductsTitle,
        description: (l) => l.dashboardKpiSalesTopProductsDesc,
        icon: Icons.local_fire_department_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        builder: (c, s, d) {
          final items = d.items();
          if (items.isEmpty) {
            return KpiEmpty(text: c.l10n.dashboardKpiEmptyPeriod);
          }
          final mx = items
              .map((e) => kd(e['amount']))
              .fold<double>(0, (a, b) => a > b ? a : b);
          return KpiBarList(
            dense: s != KpiSize.l,
            max: s == KpiSize.l ? 6 : 3,
            rows: [
              for (final e in items)
                (
                  '${e['name'] ?? '—'}',
                  moneyShort(kd(e['amount'])),
                  mx <= 0 ? 0 : kd(e['amount']) / mx
                ),
            ],
            notes: [
              for (final e in items)
                soldReturnedNote(kd(e['quantity']), kd(e['returned']))
            ],
          );
        },
      ),
      KpiDef(
        id: 'sales.top_customers',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesTopCustomersTitle,
        description: (l) => l.dashboardKpiSalesTopCustomersDesc,
        icon: Icons.emoji_events_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'amount', fmt: moneyShort),
      ),
      KpiDef(
        id: 'sales.delivery_status',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesDeliveryStatusTitle,
        description: (l) => l.dashboardKpiSalesDeliveryStatusDesc,
        icon: Icons.local_shipping_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          final pend = d.i('pending'),
              part = d.i('partial'),
              done = d.i('delivered');
          return kDonutLegend(
              c,
              s,
              [
                (
                  c.l10n.dashboardKpiPending,
                  pend.toDouble(),
                  '$pend',
                  p.accent
                ),
                (
                  c.l10n.dashboardKpiPartial,
                  part.toDouble(),
                  '$part',
                  p.primaryVariant
                ),
                (
                  c.l10n.dashboardKpiDelivered,
                  done.toDouble(),
                  '$done',
                  p.primary
                ),
              ],
              center: kCenter(
                  c, '${pend + part}', c.l10n.dashboardKpiCenterPending));
        },
      ),
      KpiDef(
        id: 'sales.recent',
        module: KpiModule.sales,
        title: (l) => l.dashboardKpiSalesRecentTitle,
        description: (l) => l.dashboardKpiSalesRecentDesc,
        icon: Icons.receipt_long_outlined,
        snapshot: true,
        sizes: const [KpiSize.l, KpiSize.w],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          final l = c.l10n;
          return KpiFitList(empty: l.dashboardKpiNoOrders, children: [
            for (final o in d.items())
              KpiListRow(
                title:
                    '${o['customer_name'] ?? o['code'] ?? l.dashboardKpiOrderFallback}',
                subtitle: '${o['code'] ?? ''} · ${shortDate(o['order_date'])}',
                trailing: moneyShortCur(
                    kd(o['grand_total']), '${o['currency'] ?? ''}'),
                badge: o['status'] == 'draft'
                    ? KpiPill(
                        text: l.dashboardKpiQuote, fg: p.ink2, bg: p.surfaceAlt)
                    : o['status'] == 'cancelled'
                        ? KpiPill(
                            text: l.dashboardKpiCancelled,
                            fg: p.ink3,
                            bg: p.surfaceAlt)
                        : switch ('${o['payment_status']}') {
                            'paid' => KpiPill(
                                text: l.dashboardKpiPaid,
                                fg: p.primaryInk,
                                bg: p.primaryTint),
                            'partial' => KpiPill(
                                text: l.dashboardKpiPartial,
                                fg: p.accentInk,
                                bg: p.accentBg),
                            _ => KpiPill(
                                text: l.dashboardKpiUnpaid,
                                fg: p.danger,
                                bg: p.dangerBg),
                          },
              ),
          ]);
        },
      ),
      // ------------------------------------------------------------ imza & hak
      KpiDef(
        id: 'signing.pending',
        module: KpiModule.signing,
        title: (l) => l.dashboardKpiSigningPendingTitle,
        description: (l) => l.dashboardKpiSigningPendingDesc,
        icon: Icons.pending_actions_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => kBigBody(c,
            value: '${d.i('count')}',
            caption: d.i('viewed') > 0
                ? c.l10n.dashboardKpiSigningViewed(d.i('viewed'))
                : c.l10n.dashboardKpiSigningWaiting),
      ),
      KpiDef(
        id: 'signing.funnel',
        module: KpiModule.signing,
        title: (l) => l.dashboardKpiSigningFunnelTitle,
        description: (l) => l.dashboardKpiSigningFunnelDesc,
        icon: Icons.filter_alt_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        builder: (c, s, d) => Column(children: [
          Expanded(
            child: KpiFunnel(dense: s != KpiSize.l, steps: [
              (c.l10n.dashboardKpiFunnelSent, d.i('sent')),
              (c.l10n.dashboardKpiFunnelViewed, d.i('viewed')),
              (c.l10n.dashboardKpiFunnelSigned, d.i('signed')),
            ]),
          ),
          if (d.i('declined') > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(c.l10n.dashboardKpiFunnelDeclined(d.i('declined')),
                  style: c.type.micro.copyWith(
                      color: c.palette.danger, fontWeight: FontWeight.w400)),
            ),
        ]),
      ),
      KpiDef(
        id: 'credits.balance',
        module: KpiModule.signing,
        title: (l) => l.dashboardKpiCreditsBalanceTitle,
        description: (l) => l.dashboardKpiCreditsBalanceDesc,
        icon: Icons.confirmation_number_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goSettings(),
        builder: (c, s, d) {
          final p = c.palette;
          final bal = d.i('balance');
          return kBigBody(c,
              value: '$bal',
              color: bal < 20 ? p.danger : null,
              caption: c.l10n
                  .dashboardKpiCreditsUsed(periodLabel(d.period), d.i('used')));
        },
      ),
    ];
