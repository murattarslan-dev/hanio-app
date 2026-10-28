import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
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
        title: 'Ciro',
        description: 'Onaylanmış satışların toplamı ve dönem içi dağılımı',
        icon: Icons.trending_up,
        sizes: const [KpiSize.w, KpiSize.s, KpiSize.l],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => kStatBody(c, s, d, fmt: moneyShort),
      ),
      KpiDef(
        id: 'sales.trend',
        module: KpiModule.sales,
        title: 'Ciro & tahsilat',
        description: 'Dönem boyunca ciro ve tahsilat eğrisi',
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
                        label: 'Ciro',
                        value: moneyShort(rev.isEmpty ? 0 : rev.last),
                        color: p.primary),
                    KpiMini(
                        label: 'Tahsilat',
                        value: moneyShort(col.isEmpty ? 0 : col.last),
                        color: p.accentInk),
                  ]),
                  const SizedBox(height: 10),
                ] else
                  Wrap(spacing: 10, children: [
                    Text('● Ciro',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: p.primary)),
                    Text('● Tahsilat',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: p.accentInk)),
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
        title: 'Ödeme durumu',
        description: 'Dönemdeki satışların ödendi / kısmi / ödenmedi dağılımı',
        icon: Icons.payments_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          final rows = [
            ('Ödendi', d.m('paid'), p.primary),
            ('Kısmi', d.m('partial'), p.accent),
            ('Ödenmedi', d.m('unpaid'), p.danger),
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
                    'sipariş'));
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
        title: 'Açık teklifler',
        description: 'İmza bekleyen taslak satış teklifleri',
        icon: Icons.request_quote_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => kBigBody(c,
            value: '${d.i('count')}',
            caption: '${moneyShort(d.d('amount'))} tutarında teklif'),
      ),
      KpiDef(
        id: 'sales.conversion',
        module: KpiModule.sales,
        title: 'Teklif dönüşümü',
        description: 'Dönemde açılan tekliflerin siparişe dönme oranı',
        icon: Icons.published_with_changes,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          final ring = KpiRing(
            fraction: d.d('rate'),
            color: p.primary,
            stroke: 9,
            center: Text(pct(d.d('rate')),
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: p.onSurface,
                    fontSize: 18)),
          );
          if (s == KpiSize.s) {
            return kRingSmall(
                c, ring, '${d.i('confirmed')} / ${d.i('created')} onaylandı');
          }
          return Row(children: [
            ring,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KpiMini(label: 'Açılan teklif', value: '${d.i('created')}'),
                    const SizedBox(height: 8),
                    KpiMini(
                        label: 'Siparişe dönen',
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
        title: 'Ortalama sipariş',
        description: 'Onaylanmış satışların ortalama tutarı',
        icon: Icons.calculate_outlined,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              KpiValue(
                  value: moneyShort(d.d('value')),
                  delta: pctDelta(d.d('value'), d.d('prev')),
                  size: 24),
              const SizedBox(height: 6),
              Text(
                  '${d.i('count')} sipariş · ${periodLabel(d.period).toLowerCase()}',
                  style: TextStyle(fontSize: 11.5, color: c.palette.ink2)),
            ]),
      ),
      KpiDef(
        id: 'sales.top_products',
        module: KpiModule.sales,
        title: 'En çok satanlar',
        description:
            'Dönemde en yüksek satış tutarına ulaşan ürünler; satılan ve geri alınan adet',
        icon: Icons.local_fire_department_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        builder: (c, s, d) {
          final items = d.items();
          if (items.isEmpty) {
            return const KpiEmpty(text: 'Bu dönemde kayıt yok');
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
        title: 'En iyi müşteriler',
        description: 'Dönemde en çok satış yapılan müşteriler',
        icon: Icons.emoji_events_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'amount', fmt: moneyShort),
      ),
      KpiDef(
        id: 'sales.delivery_status',
        module: KpiModule.sales,
        title: 'Teslimat durumu',
        description: 'Dönemdeki siparişlerin teslim edilme durumu',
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
                ('Bekliyor', pend.toDouble(), '$pend', p.accent),
                ('Kısmi', part.toDouble(), '$part', p.primaryVariant),
                ('Teslim edildi', done.toDouble(), '$done', p.primary),
              ],
              center: kCenter(c, '${pend + part}', 'bekleyen'));
        },
      ),
      KpiDef(
        id: 'sales.recent',
        module: KpiModule.sales,
        title: 'Son siparişler',
        description: 'En son oluşturulan satış siparişleri ve teklifler',
        icon: Icons.receipt_long_outlined,
        snapshot: true,
        sizes: const [KpiSize.l, KpiSize.w],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) {
          final p = c.palette;
          return KpiFitList(empty: 'Sipariş yok', children: [
            for (final o in d.items())
              KpiListRow(
                title: '${o['customer_name'] ?? o['code'] ?? 'Sipariş'}',
                subtitle: '${o['code'] ?? ''} · ${shortDate(o['order_date'])}',
                trailing: moneyShortCur(
                    kd(o['grand_total']), '${o['currency'] ?? ''}'),
                badge: o['status'] == 'draft'
                    ? KpiPill(text: 'Teklif', fg: p.ink2, bg: p.surfaceAlt)
                    : o['status'] == 'cancelled'
                        ? KpiPill(text: 'İptal', fg: p.ink3, bg: p.surfaceAlt)
                        : switch ('${o['payment_status']}') {
                            'paid' => KpiPill(
                                text: 'Ödendi',
                                fg: p.primaryInk,
                                bg: p.primaryTint),
                            'partial' => KpiPill(
                                text: 'Kısmi', fg: p.accentInk, bg: p.accentBg),
                            _ => KpiPill(
                                text: 'Ödenmedi', fg: p.danger, bg: p.dangerBg),
                          },
              ),
          ]);
        },
      ),
      // ------------------------------------------------------------ imza & hak
      KpiDef(
        id: 'signing.pending',
        module: KpiModule.signing,
        title: 'İmza bekleyenler',
        description: 'Müşteriye gönderilmiş, henüz imzalanmamış teklifler',
        icon: Icons.pending_actions_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goOrders(),
        builder: (c, s, d) => kBigBody(c,
            value: '${d.i('count')}',
            caption: d.i('viewed') > 0
                ? '${d.i('viewed')} tanesi müşteri tarafından açıldı'
                : 'imza talebi bekliyor'),
      ),
      KpiDef(
        id: 'signing.funnel',
        module: KpiModule.signing,
        title: 'İmza hunisi',
        description:
            'Gönderilen imza taleplerinin görüntülenme ve imzalanma oranı',
        icon: Icons.filter_alt_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        builder: (c, s, d) => Column(children: [
          Expanded(
            child: KpiFunnel(dense: s != KpiSize.l, steps: [
              ('Gönderildi', d.i('sent')),
              ('Açıldı', d.i('viewed')),
              ('İmzalandı', d.i('signed')),
            ]),
          ),
          if (d.i('declined') > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('${d.i('declined')} talep reddedildi',
                  style: TextStyle(fontSize: 11, color: c.palette.danger)),
            ),
        ]),
      ),
      KpiDef(
        id: 'credits.balance',
        module: KpiModule.signing,
        title: 'Teklif hakkı',
        description: 'Kalan teklif hakkı ve dönemde kullanılan miktar',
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
              caption:
                  '${periodLabel(d.period)} ${d.i('used')} hak kullanıldı');
        },
      ),
    ];
