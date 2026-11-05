import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/utils/format.dart';
import '../../../../bundles/bundles_module.dart';
import '../../../../leads/leads_module.dart';
import '../../../../partners/partners_module.dart';
import '../../../../products/products_module.dart';
import '../../../../stock/stock_module.dart';
import '../../../../survey/survey_module.dart';
import '../../../../tasks/tasks_module.dart';
import '../../../../visits/visits_module.dart';
import '../../../../warehouses/warehouses_module.dart';
import '../../../logic/kpi_format.dart';
import '../../../logic/kpi_layout.dart';
import 'kpi_card_parts.dart';
import 'kpi_def.dart';
import 'kpi_visuals.dart';

const _leadStatus = [
  ('new', 'Yeni'),
  ('contacted', 'İletişimde'),
  ('qualified', 'Nitelikli'),
  ('proposal', 'Teklif'),
  ('won', 'Kazanıldı'),
];

/// Stok, CRM, saha ve gorev kartlari.
List<KpiDef> opsKpis() => [
      // ------------------------------------------------------------ stok
      KpiDef(
        id: 'stock.critical',
        module: KpiModule.stock,
        title: 'Kritik stok',
        description: 'Minimum stok seviyesinin altına düşen ürünler',
        icon: Icons.warning_amber_rounded,
        snapshot: true,
        sizes: const [KpiSize.s, KpiSize.w, KpiSize.l],
        onTap: (c) => c.goProductsLowStock(),
        builder: (c, s, d) {
          final p = c.palette;
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: '${d.i('count')}',
                color: d.i('count') > 0 ? p.danger : null,
                caption: d.i('count') == 0
                    ? 'Tüm ürünler eşiğin üstünde'
                    : 'ürün eşiğin altında');
          }
          return KpiFitList(
              empty: 'Eşiğin altında ürün yok',
              rowHeight: 36,
              children: [
                for (final e in d.items())
                  KpiListRow(
                    avatar: false,
                    title: '${e['name'] ?? ''}',
                    subtitle: '${e['warehouse'] ?? ''}',
                    trailing: '${qty(e['quantity'])} / ${qty(e['min'])}',
                    trailingColor: p.danger,
                    // Satir urun detayini acar (API product_id veriyorsa).
                    onTap: '${e['product_id'] ?? ''}'.isEmpty
                        ? null
                        : () => c.goProductDetail('${e['product_id']}'),
                  ),
              ]);
        },
      ),
      KpiDef(
        id: 'stock.summary',
        module: KpiModule.stock,
        title: 'Stok özeti',
        description:
            'Toplam miktar, kalem sayısı, maliyet değeri ve en çok bulunanlar',
        icon: Icons.inventory_2_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.s, KpiSize.l],
        onTap: (c) => c.goWarehouses(),
        builder: (c, s, d) {
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: numShort(d.d('total_quantity')),
                caption:
                    '${d.i('product_count')} kalem · ${moneyShort(d.d('value_try'))}');
          }
          final top = d.items('top');
          final mx = top
              .map((e) => kd(e['quantity']))
              .fold<double>(0, (a, v) => v > a ? v : a);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                kMiniRow([
                  KpiMini(
                      label: 'Miktar', value: numShort(d.d('total_quantity'))),
                  KpiMini(label: 'Kalem', value: '${d.i('product_count')}'),
                  KpiMini(
                      label: 'Maliyet değeri',
                      value: moneyShort(d.d('value_try')),
                      color: c.palette.primary),
                ]),
                const SizedBox(height: 8),
                Expanded(
                  child: KpiBarList(
                    dense: s != KpiSize.l,
                    max: s == KpiSize.l ? 3 : 2,
                    rows: [
                      for (final e in top)
                        (
                          '${e['name']}',
                          qty(e['quantity']),
                          mx <= 0 ? 0 : kd(e['quantity']) / mx
                        )
                    ],
                  ),
                ),
              ]);
        },
      ),
      KpiDef(
        id: 'stock.by_warehouse',
        module: KpiModule.stock,
        title: 'Depo dağılımı',
        description: 'Depolardaki toplam stok miktarı',
        icon: Icons.warehouse_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goWarehouses(),
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'quantity', fmt: (v) => qty(v)),
      ),
      KpiDef(
        id: 'stock.movements',
        module: KpiModule.stock,
        title: 'Stok hareketleri',
        description: 'Dönem içindeki stok girişleri ve çıkışları',
        icon: Icons.swap_vert,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goStockMovements(),
        builder: (c, s, d) {
          final p = c.palette;
          final inS = kdl(d['in']), outS = kdl(d['out']);
          double sum(List<double> l) => l.fold<double>(0, (a, b) => a + b);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 12, children: [
                  Text('● Giriş ${numShort(sum(inS))}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.primary)),
                  Text('● Çıkış ${numShort(sum(outS))}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.accentInk)),
                ]),
                const SizedBox(height: 6),
                Expanded(
                    child: KpiLineChart(
                        series: [(inS, p.primary), (outS, p.accent)],
                        labels: ksl(d['labels']))),
              ]);
        },
      ),
      KpiDef(
        id: 'stock.bundles',
        module: KpiModule.stock,
        title: 'Paket satışları',
        description: 'Dönemde en çok satılan ürün paketleri',
        icon: Icons.widgets_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goBundles(),
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'amount', fmt: moneyShort),
      ),
      // ------------------------------------------------------------ crm
      KpiDef(
        id: 'crm.partners',
        module: KpiModule.crm,
        title: 'Partnerler',
        description: 'Müşteri, tedarikçi ve açık aday sayıları',
        icon: Icons.groups_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.s, KpiSize.l],
        onTap: (c) => c.goPartners(),
        builder: (c, s, d) {
          final p = c.palette;
          final cu = d.i('customers'), su = d.i('suppliers'), le = d.i('leads');
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: '${cu + su + le}',
                caption: '$cu müşteri · $su tedarikçi · $le aday');
          }
          return kDonutLegend(
              c,
              s,
              [
                ('Müşteri', cu.toDouble(), '$cu', p.primary),
                ('Tedarikçi', su.toDouble(), '$su', p.primaryVariant),
                ('Aday', le.toDouble(), '$le', p.accent),
              ],
              center: kCenter(c, '${cu + su + le}', 'toplam'));
        },
      ),
      KpiDef(
        id: 'crm.new_customers',
        module: KpiModule.crm,
        title: 'Yeni müşteriler',
        description: 'Dönemde eklenen müşteri sayısı',
        icon: Icons.person_add_alt,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goPartners(),
        builder: (c, s, d) => kStatBody(c, s, d, fmt: (v) => '${v.round()}'),
      ),
      KpiDef(
        id: 'crm.lead_funnel',
        module: KpiModule.crm,
        title: 'Aday hunisi',
        description: 'Adayların satış aşamalarına göre dağılımı',
        icon: Icons.filter_list,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goLeads(),
        builder: (c, s, d) {
          final steps = s == KpiSize.l
              ? _leadStatus
              : _leadStatus.where((e) => e.$1 != 'contacted').toList();
          return Column(children: [
            Expanded(
                child: KpiFunnel(
                    dense: s != KpiSize.l,
                    steps: [for (final e in steps) (e.$2, d.i(e.$1))])),
            if (d.i('lost') > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('${d.i('lost')} aday kaybedildi',
                    style: TextStyle(fontSize: 11, color: c.palette.ink3)),
              ),
          ]);
        },
      ),
      KpiDef(
        id: 'crm.lead_sources',
        module: KpiModule.crm,
        title: 'Aday kaynakları',
        description: 'Dönemde gelen adayların kaynağa göre dağılımı',
        icon: Icons.campaign_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goLeads(),
        builder: (c, s, d) {
          final p = c.palette;
          final items = d.items();
          if (items.isEmpty) return const KpiEmpty(text: 'Bu dönemde aday yok');
          final total = items.fold<int>(0, (a, e) => a + ki(e['count']));
          return kDonutLegend(
              c,
              s,
              [
                for (var i = 0; i < items.length && i < 5; i++)
                  (
                    '${items[i]['source']}',
                    kd(items[i]['count']),
                    '${ki(items[i]['count'])}',
                    p.chartSeries[i % p.chartSeries.length]
                  ),
              ],
              center: kCenter(c, '$total', 'aday'));
        },
      ),
      KpiDef(
        id: 'crm.dormant',
        module: KpiModule.crm,
        title: 'Uyuyan müşteriler',
        description: '60 günden uzun süredir sipariş vermeyen müşteriler',
        icon: Icons.bedtime_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l, KpiSize.s],
        onTap: (c) => c.goPartners(),
        builder: (c, s, d) {
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: '${d.i('count')}',
                caption: '${d.i('days')} gündür sipariş yok');
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    '${d.i('count')} müşteri ${d.i('days')}+ gündür sipariş vermedi',
                    style: TextStyle(fontSize: 11.5, color: c.palette.ink2)),
                const SizedBox(height: 4),
                Expanded(
                  child: KpiFitList(
                      empty: 'Uyuyan müşteri yok',
                      rowHeight: 38,
                      children: [
                        for (final e in d.items())
                          KpiListRow(
                            title: '${e['name'] ?? ''}',
                            subtitle:
                                'Son sipariş ${shortDate(e['last_order_date'])}',
                            trailing: '${daysSince(e['last_order_date'])} gün',
                            trailingColor: c.palette.accentInk,
                          ),
                      ]),
                ),
              ]);
        },
      ),
      // ------------------------------------------------------------ saha
      KpiDef(
        id: 'field.visits',
        module: KpiModule.field,
        title: 'Ziyaretler',
        description: 'Dönemdeki ziyaret sayısı ve şu an açık ziyaretler',
        icon: Icons.directions_walk,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goVisits(),
        builder: (c, s, d) => kStatBody(c, s, d,
            fmt: (v) => '${v.round()}',
            extra:
                d.i('open') > 0 ? '${d.i('open')} ziyaret şu an açık' : null),
      ),
      KpiDef(
        id: 'field.heatmap',
        module: KpiModule.field,
        title: 'Ziyaret yoğunluğu',
        description: 'Ziyaretlerin gün ve saate göre dağılımı',
        icon: Icons.grid_on,
        sizes: const [KpiSize.l, KpiSize.w],
        onTap: (c) => c.goVisits(),
        builder: (c, s, d) => KpiHeatmap(
          cells: [for (final r in (d['cells'] as List? ?? const [])) kdl(r)],
        ),
      ),
      KpiDef(
        id: 'field.by_user',
        module: KpiModule.field,
        title: 'Temsilci performansı',
        description: 'Dönemde temsilci başına yapılan ziyaret sayısı',
        icon: Icons.badge_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goVisits(),
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'count', fmt: (v) => '${v.round()}'),
      ),
      KpiDef(
        id: 'field.survey',
        module: KpiModule.field,
        title: 'Ziyaret anketi',
        description: 'Puan ve evet/hayır sorularının dönem ortalaması',
        icon: Icons.fact_check_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goSurveyQuestions(),
        builder: (c, s, d) {
          final items = d.items();
          if (items.isEmpty) {
            return const KpiEmpty(text: 'Bu dönemde anket cevabı yok');
          }
          return KpiBarList(
            dense: s != KpiSize.l,
            max: s == KpiSize.l ? 5 : 3,
            rows: [
              for (final e in items)
                e['type'] == 'boolean'
                    ? (
                        '${e['question']}',
                        '${pct(kd(e['avg']))} evet',
                        kd(e['avg'])
                      )
                    : (
                        '${e['question']}',
                        '${kd(e['avg']).toStringAsFixed(1).replaceAll('.', ',')} / 5',
                        kd(e['avg']) / 5
                      ),
            ],
          );
        },
      ),
      // ------------------------------------------------------------ gorevler
      KpiDef(
        id: 'tasks.status',
        module: KpiModule.tasks,
        title: 'Görev durumu',
        description: 'Yapılacak, devam eden ve tamamlanan görevler',
        icon: Icons.donut_large,
        snapshot: true,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goTasks(),
        builder: (c, s, d) {
          final p = c.palette;
          final todo = d.i('todo'),
              prog = d.i('in_progress'),
              done = d.i('done');
          final total = todo + prog + done;
          final f = total == 0 ? 0.0 : done / total;
          final ring = KpiRing(
            fraction: f,
            color: p.primary,
            stroke: 9,
            center: Text(pct(f),
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: p.onSurface)),
          );
          if (s == KpiSize.s) {
            return kRingSmall(c, ring, '$done / $total tamamlandı');
          }
          return Row(children: [
            ring,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    KpiLegendRow(
                        color: p.ink3,
                        label: 'Yapılacak',
                        value: '$todo',
                        dense: true),
                    KpiLegendRow(
                        color: p.accent,
                        label: 'Devam ediyor',
                        value: '$prog',
                        dense: true),
                    KpiLegendRow(
                        color: p.primary,
                        label: 'Tamamlandı',
                        value: '$done',
                        dense: true),
                  ]),
            ),
          ]);
        },
      ),
      KpiDef(
        id: 'tasks.mine',
        module: KpiModule.tasks,
        title: 'Görevlerim',
        description: 'Vadesine göre sıralı açık görevler',
        icon: Icons.checklist_rtl,
        snapshot: true,
        sizes: const [KpiSize.l, KpiSize.w],
        onTap: (c) => c.goTasks(),
        builder: (c, s, d) {
          final p = c.palette;
          return KpiFitList(empty: 'Açık görev yok', rowHeight: 38, children: [
            for (final t in d.items())
              KpiListRow(
                avatar: false,
                title: '${t['title'] ?? ''}',
                subtitle: t['due_date'] == null
                    ? 'Vadesiz'
                    : (daysSince(t['due_date']) > 0
                        ? 'Gecikti · ${shortDate(t['due_date'])}'
                        : shortDate(t['due_date'])),
                badge: switch ('${t['priority']}') {
                  'high' =>
                    KpiPill(text: 'Yüksek', fg: p.danger, bg: p.dangerBg),
                  'low' => KpiPill(text: 'Düşük', fg: p.ink2, bg: p.surfaceAlt),
                  _ =>
                    KpiPill(text: 'Orta', fg: p.primaryInk, bg: p.primaryTint),
                },
              ),
          ]);
        },
      ),
      KpiDef(
        id: 'tasks.overdue',
        module: KpiModule.tasks,
        title: 'Gecikmiş görevler',
        description: 'Vadesi geçmiş, tamamlanmamış görevler',
        icon: Icons.alarm_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goTasksOverdue(),
        builder: (c, s, d) => kBigBody(c,
            value: '${d.i('count')}',
            color: d.i('count') > 0 ? c.palette.danger : null,
            caption: d.i('count') == 0
                ? 'Gecikmiş görev yok'
                : '${d.i('high')} tanesi yüksek öncelikli'),
      ),
      KpiDef(
        id: 'tasks.completed',
        module: KpiModule.tasks,
        title: 'Tamamlanan görevler',
        description: 'Dönemde tamamlanan görev sayısı',
        icon: Icons.task_alt,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goTasks(),
        builder: (c, s, d) => kStatBody(c, s, d,
            fmt: (v) => '${v.round()}', color: c.palette.primary),
      ),
    ];
