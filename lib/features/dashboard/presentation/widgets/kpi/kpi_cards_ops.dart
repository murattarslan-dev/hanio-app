import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../l10n/l10n.dart';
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

List<(String, String)> _leadStatus(AppLocalizations l) => [
      ('new', l.dashboardKpiLeadNew),
      ('contacted', l.dashboardKpiLeadContacted),
      ('qualified', l.dashboardKpiLeadQualified),
      ('proposal', l.dashboardKpiLeadProposal),
      ('won', l.dashboardKpiLeadWon),
    ];

/// Stok, CRM, saha ve gorev kartlari.
List<KpiDef> opsKpis() => [
      // ------------------------------------------------------------ stok
      KpiDef(
        id: 'stock.critical',
        module: KpiModule.stock,
        title: (l) => l.dashboardKpiStockCriticalTitle,
        description: (l) => l.dashboardKpiStockCriticalDesc,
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
                    ? c.l10n.dashboardKpiCriticalNone
                    : c.l10n.dashboardKpiCriticalCaption);
          }
          return KpiFitList(
              empty: c.l10n.dashboardKpiCriticalEmpty,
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
        title: (l) => l.dashboardKpiStockSummaryTitle,
        description: (l) => l.dashboardKpiStockSummaryDesc,
        icon: Icons.inventory_2_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.s, KpiSize.l],
        onTap: (c) => c.goWarehouses(),
        builder: (c, s, d) {
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: numShort(d.d('total_quantity')),
                caption: c.l10n.dashboardKpiStockSummarySmall(
                    d.i('product_count'), moneyShort(d.d('value_try'))));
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
                      label: c.l10n.dashboardKpiQuantity,
                      value: numShort(d.d('total_quantity'))),
                  KpiMini(
                      label: c.l10n.dashboardKpiItems,
                      value: '${d.i('product_count')}'),
                  KpiMini(
                      label: c.l10n.dashboardKpiCostValue,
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
        title: (l) => l.dashboardKpiStockByWarehouseTitle,
        description: (l) => l.dashboardKpiStockByWarehouseDesc,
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
        title: (l) => l.dashboardKpiStockMovementsTitle,
        description: (l) => l.dashboardKpiStockMovementsDesc,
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
                  Text('● ${c.l10n.dashboardKpiStockIn(numShort(sum(inS)))}',
                      style: c.type.micro.copyWith(
                          fontWeight: FontWeight.w700, color: p.primary)),
                  Text('● ${c.l10n.dashboardKpiStockOut(numShort(sum(outS)))}',
                      style: c.type.micro.copyWith(
                          fontWeight: FontWeight.w700, color: p.accentInk)),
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
        title: (l) => l.dashboardKpiStockBundlesTitle,
        description: (l) => l.dashboardKpiStockBundlesDesc,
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
        title: (l) => l.dashboardKpiCrmPartnersTitle,
        description: (l) => l.dashboardKpiCrmPartnersDesc,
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
                caption: c.l10n.dashboardKpiPartnersSmall(cu, su, le));
          }
          return kDonutLegend(
              c,
              s,
              [
                (c.l10n.dashboardKpiCustomer, cu.toDouble(), '$cu', p.primary),
                (
                  c.l10n.dashboardKpiSupplier,
                  su.toDouble(),
                  '$su',
                  p.primaryVariant
                ),
                (c.l10n.dashboardKpiLead, le.toDouble(), '$le', p.accent),
              ],
              center: kCenter(
                  c, '${cu + su + le}', c.l10n.dashboardKpiCenterTotal));
        },
      ),
      KpiDef(
        id: 'crm.new_customers',
        module: KpiModule.crm,
        title: (l) => l.dashboardKpiCrmNewCustomersTitle,
        description: (l) => l.dashboardKpiCrmNewCustomersDesc,
        icon: Icons.person_add_alt,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goPartners(),
        builder: (c, s, d) => kStatBody(c, s, d, fmt: (v) => '${v.round()}'),
      ),
      KpiDef(
        id: 'crm.lead_funnel',
        module: KpiModule.crm,
        title: (l) => l.dashboardKpiCrmLeadFunnelTitle,
        description: (l) => l.dashboardKpiCrmLeadFunnelDesc,
        icon: Icons.filter_list,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goLeads(),
        builder: (c, s, d) {
          final all = _leadStatus(c.l10n);
          final steps = s == KpiSize.l
              ? all
              : all.where((e) => e.$1 != 'contacted').toList();
          return Column(children: [
            Expanded(
                child: KpiFunnel(
                    dense: s != KpiSize.l,
                    steps: [for (final e in steps) (e.$2, d.i(e.$1))])),
            if (d.i('lost') > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(c.l10n.dashboardKpiLeadsLost(d.i('lost')),
                    style: c.type.micro.copyWith(fontWeight: FontWeight.w400)),
              ),
          ]);
        },
      ),
      KpiDef(
        id: 'crm.lead_sources',
        module: KpiModule.crm,
        title: (l) => l.dashboardKpiCrmLeadSourcesTitle,
        description: (l) => l.dashboardKpiCrmLeadSourcesDesc,
        icon: Icons.campaign_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goLeads(),
        builder: (c, s, d) {
          final p = c.palette;
          final items = d.items();
          if (items.isEmpty) {
            return KpiEmpty(text: c.l10n.dashboardKpiNoLeads);
          }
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
              center: kCenter(c, '$total', c.l10n.dashboardKpiCenterLeads));
        },
      ),
      KpiDef(
        id: 'crm.dormant',
        module: KpiModule.crm,
        title: (l) => l.dashboardKpiCrmDormantTitle,
        description: (l) => l.dashboardKpiCrmDormantDesc,
        icon: Icons.bedtime_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l, KpiSize.s],
        onTap: (c) => c.goPartners(),
        builder: (c, s, d) {
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: '${d.i('count')}',
                caption: c.l10n.dashboardKpiDormantSmall(d.i('days')));
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    c.l10n
                        .dashboardKpiDormantCaption(d.i('count'), d.i('days')),
                    style: c.type.caption.copyWith(color: c.palette.ink2)),
                const SizedBox(height: 4),
                Expanded(
                  child: KpiFitList(
                      empty: c.l10n.dashboardKpiDormantNone,
                      rowHeight: 38,
                      children: [
                        for (final e in d.items())
                          KpiListRow(
                            title: '${e['name'] ?? ''}',
                            subtitle: c.l10n.dashboardKpiLastOrder(
                                shortDate(e['last_order_date'])),
                            trailing: c.l10n.dashboardKpiDays(
                                daysSince(e['last_order_date'])),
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
        title: (l) => l.dashboardKpiFieldVisitsTitle,
        description: (l) => l.dashboardKpiFieldVisitsDesc,
        icon: Icons.directions_walk,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goVisits(),
        builder: (c, s, d) => kStatBody(c, s, d,
            fmt: (v) => '${v.round()}',
            extra: d.i('open') > 0
                ? c.l10n.dashboardKpiVisitsOpen(d.i('open'))
                : null),
      ),
      KpiDef(
        id: 'field.heatmap',
        module: KpiModule.field,
        title: (l) => l.dashboardKpiFieldHeatmapTitle,
        description: (l) => l.dashboardKpiFieldHeatmapDesc,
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
        title: (l) => l.dashboardKpiFieldByUserTitle,
        description: (l) => l.dashboardKpiFieldByUserDesc,
        icon: Icons.badge_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goVisits(),
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'count', fmt: (v) => '${v.round()}'),
      ),
      KpiDef(
        id: 'field.survey',
        module: KpiModule.field,
        title: (l) => l.dashboardKpiFieldSurveyTitle,
        description: (l) => l.dashboardKpiFieldSurveyDesc,
        icon: Icons.fact_check_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goSurveyQuestions(),
        builder: (c, s, d) {
          final items = d.items();
          if (items.isEmpty) {
            return KpiEmpty(text: c.l10n.dashboardKpiNoSurvey);
          }
          return KpiBarList(
            dense: s != KpiSize.l,
            max: s == KpiSize.l ? 5 : 3,
            rows: [
              for (final e in items)
                e['type'] == 'boolean'
                    ? (
                        '${e['question']}',
                        c.l10n.dashboardKpiSurveyYes(pct(kd(e['avg']))),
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
        title: (l) => l.dashboardKpiTasksStatusTitle,
        description: (l) => l.dashboardKpiTasksStatusDesc,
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
            center: Text(pct(f), style: c.type.subtitle),
          );
          if (s == KpiSize.s) {
            return kRingSmall(
                c, ring, c.l10n.dashboardKpiTasksDone(done, total));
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
                        label: c.l10n.dashboardKpiTaskTodo,
                        value: '$todo',
                        dense: true),
                    KpiLegendRow(
                        color: p.accent,
                        label: c.l10n.dashboardKpiTaskInProgress,
                        value: '$prog',
                        dense: true),
                    KpiLegendRow(
                        color: p.primary,
                        label: c.l10n.dashboardKpiTaskDone,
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
        title: (l) => l.dashboardKpiTasksMineTitle,
        description: (l) => l.dashboardKpiTasksMineDesc,
        icon: Icons.checklist_rtl,
        snapshot: true,
        sizes: const [KpiSize.l, KpiSize.w],
        onTap: (c) => c.goTasks(),
        builder: (c, s, d) {
          final p = c.palette;
          final l = c.l10n;
          return KpiFitList(
              empty: l.dashboardKpiNoOpenTasks,
              rowHeight: 38,
              children: [
                for (final t in d.items())
                  KpiListRow(
                    avatar: false,
                    title: '${t['title'] ?? ''}',
                    subtitle: t['due_date'] == null
                        ? l.dashboardKpiNoDue
                        : (daysSince(t['due_date']) > 0
                            ? l.dashboardKpiOverdueOn(shortDate(t['due_date']))
                            : shortDate(t['due_date'])),
                    badge: switch ('${t['priority']}') {
                      'high' => KpiPill(
                          text: l.dashboardKpiPriorityHigh,
                          fg: p.danger,
                          bg: p.dangerBg),
                      'low' => KpiPill(
                          text: l.dashboardKpiPriorityLow,
                          fg: p.ink2,
                          bg: p.surfaceAlt),
                      _ => KpiPill(
                          text: l.dashboardKpiPriorityMedium,
                          fg: p.primaryInk,
                          bg: p.primaryTint),
                    },
                  ),
              ]);
        },
      ),
      KpiDef(
        id: 'tasks.overdue',
        module: KpiModule.tasks,
        title: (l) => l.dashboardKpiTasksOverdueTitle,
        description: (l) => l.dashboardKpiTasksOverdueDesc,
        icon: Icons.alarm_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goTasksOverdue(),
        builder: (c, s, d) => kBigBody(c,
            value: '${d.i('count')}',
            color: d.i('count') > 0 ? c.palette.danger : null,
            caption: d.i('count') == 0
                ? c.l10n.dashboardKpiOverdueTasksNone
                : c.l10n.dashboardKpiOverdueTasksHigh(d.i('high'))),
      ),
      KpiDef(
        id: 'tasks.completed',
        module: KpiModule.tasks,
        title: (l) => l.dashboardKpiTasksCompletedTitle,
        description: (l) => l.dashboardKpiTasksCompletedDesc,
        icon: Icons.task_alt,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goTasks(),
        builder: (c, s, d) => kStatBody(c, s, d,
            fmt: (v) => '${v.round()}', color: c.palette.primary),
      ),
    ];
