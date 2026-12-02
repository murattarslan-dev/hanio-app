import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/stock_history.dart';
import '../../logic/warehouse_report_cubit.dart';
import '../../../../l10n/l10n.dart';

/// Gruplama adi (cip etiketi, sayfa basligi).
String stockGroupLabel(AppLocalizations l, StockGroup g) => switch (g) {
      StockGroup.product => l.warehousesReportGroupProduct,
      StockGroup.category => l.warehousesReportGroupCategory,
      StockGroup.brand => l.warehousesReportGroupBrand,
    };

String _rangeLabel(AppLocalizations l, StockRange r) => switch (r) {
      StockRange.d30 => l.warehousesReportRange30,
      StockRange.d90 => l.warehousesReportRange90,
      StockRange.y1 => l.warehousesReportRange1y,
    };

/// Depo detayi "Raporlar" bolumu: urun / kategori / marka bazinda zamana gore
/// stok miktari (cizgi grafik) + seri filtresi. [WarehouseReportCubit] ister.
class StockReportCard extends StatelessWidget {
  const StockReportCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseReportCubit, WarehouseReportState>(
      builder: (context, s) {
        final cubit = context.read<WarehouseReportCubit>();
        final total = s.history.series.length;
        final l = context.l10n;
        return HanioSectionCard(
          label: l.warehousesReportTitle,
          action: total == 0
              ? null
              : _FilterButton(
                  count: s.selected?.length,
                  onTap: () => _openFilter(context, s),
                ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.warehousesReportSubtitle, style: context.type.button),
            const SizedBox(height: 12),
            HanioFilterChips(
              filters: [
                for (final g in StockGroup.values)
                  HanioFilter(g.name, stockGroupLabel(l, g))
              ],
              selected: s.group.name,
              onSelect: (v) => cubit.setGroup(StockGroup.values.byName(v)),
            ),
            const SizedBox(height: 8),
            HanioFilterChips(
              filters: [
                for (final r in StockRange.values)
                  HanioFilter(r.name, _rangeLabel(l, r))
              ],
              selected: s.range.name,
              onSelect: (v) => cubit.setRange(StockRange.values.byName(v)),
            ),
            const SizedBox(height: 16),
            _body(context, s),
          ]),
        );
      },
    );
  }

  Widget _body(BuildContext context, WarehouseReportState s) {
    final p = context.palette;
    final loading = s.status == WarehouseReportStatus.loading;
    final l = context.l10n;
    if (s.status == WarehouseReportStatus.error && s.history.series.isEmpty) {
      return _placeholder(context, s.error ?? l.warehousesReportLoadError,
          retry: () => context.read<WarehouseReportCubit>().load());
    }
    if (s.history.dates.isEmpty) {
      return loading
          ? const SizedBox(
              height: 220, child: Center(child: CircularProgressIndicator()))
          : _placeholder(context, l.warehousesReportNoMovement);
    }
    final visible = s.visible;
    if (visible.isEmpty) {
      return _placeholder(context, l.warehousesReportSelectedNoMovement);
    }

    final colors = p.chartSeries;
    Color colorOf(StockSeries x) =>
        colors[s.colorIndexOf(x.key) % colors.length];

    // Yeniden yuklemede onceki cizim soluk kalir (yerlesim kaymaz).
    return Opacity(
      opacity: loading ? 0.45 : 1,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 230,
          child: StockLineChart(
            dates: s.history.dates,
            interval: s.history.interval,
            series: visible,
            colorOf: colorOf,
          ),
        ),
        const SizedBox(height: 14),
        // Lejant: renk anahtari + ad + guncel miktar (renk tek basina kimlik tasimaz).
        Wrap(spacing: 16, runSpacing: 8, children: [
          for (final x in visible)
            _LegendItem(color: colorOf(x), label: x.label, value: x.current),
        ]),
        if (s.selected == null && s.history.series.length > visible.length) ...[
          const SizedBox(height: 10),
          Text(
              l.warehousesReportTopShown(
                  visible.length,
                  stockGroupLabel(l, s.group).toLowerCase(),
                  s.history.series.length),
              style: context.type.caption),
        ],
      ]),
    );
  }

  Widget _placeholder(BuildContext context, String text,
      {VoidCallback? retry}) {
    final p = context.palette;
    return SizedBox(
      height: 140,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.show_chart, size: 26, color: p.ink3),
          const SizedBox(height: 8),
          Text(text,
              textAlign: TextAlign.center,
              style: context.type.bodySm.copyWith(color: p.ink3)),
          if (retry != null)
            TextButton(onPressed: retry, child: Text(context.l10n.commonRetry)),
        ]),
      ),
    );
  }

  Future<void> _openFilter(BuildContext context, WarehouseReportState s) async {
    final cubit = context.read<WarehouseReportCubit>();
    final picked = await showModalBottomSheet<Set<String>?>(
      context: context,
      isScrollControlled: true,
      // Kabugun yuzen hub'i sheet'in ustunde kalmasin.
      useRootNavigator: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SafeArea(
        top: false,
        child: _SeriesFilterSheet(
          group: s.group,
          series: s.history.series,
          initial: s.visible.map((e) => e.key).toSet(),
        ),
      ),
    );
    // Sheet "Varsayilan" ile bos set doner; disari dokunulursa null (degisiklik yok).
    if (picked != null) cubit.setSelected(picked);
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        // Dokunma hedefi >= 44 dp; Align icerigi ortalar, genislige yayilmaz.
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.tune, size: 16, color: p.primaryInk),
              const SizedBox(width: 5),
              Text(
                  count == null
                      ? context.l10n.warehousesReportFilter
                      : context.l10n.warehousesReportFilterCount(count!),
                  style: context.type.bodySm.copyWith(
                      fontWeight: FontWeight.w800, color: p.primaryInk)),
            ])),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem(
      {required this.color, required this.label, required this.value});
  final Color color;
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(2))),
      const SizedBox(width: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 170),
        child: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.label.copyWith(fontWeight: FontWeight.w400)),
      ),
      const SizedBox(width: 5),
      Text(qty(value),
          style: context.type.label
              .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
    ]);
  }
}

/// Cok serili cizgi grafik: tek eksen, 2px cizgiler, dikey imlecle tum
/// serilerin degerini gosteren ipucu.
class StockLineChart extends StatelessWidget {
  const StockLineChart({
    super.key,
    required this.dates,
    required this.interval,
    required this.series,
    required this.colorOf,
  });

  final List<DateTime> dates;
  final String interval;
  final List<StockSeries> series;
  final Color Function(StockSeries) colorOf;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = dates.length;
    var lo = 0.0, hi = 0.0;
    for (final s in series) {
      for (final v in s.values) {
        lo = math.min(lo, v);
        hi = math.max(hi, v);
      }
    }
    if (hi == lo) hi = lo + 1;
    final step = _niceStep((hi - lo) / 4);
    final minY = (lo / step).floor() * step;
    final maxY = (hi / step).ceil() * step;
    final labelEvery = math.max(1, (n / 4).ceil());
    final axisStyle = context.type.micro.copyWith(fontWeight: FontWeight.w400);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(1, n - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (v) =>
              FlLine(color: v == 0 ? p.line2 : p.line, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: step,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(_compact(v), style: axisStyle),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.round();
                if (v != i || i < 0 || i >= n) return const SizedBox.shrink();
                // Son nokta her zaman, digerleri esit aralikla (sona cok yakinsa atlanir).
                final show = i == n - 1 ||
                    (i % labelEvery == 0 && n - 1 - i >= labelEvery / 2);
                if (!show) return const SizedBox.shrink();
                return SideTitleWidget(
                    meta: meta,
                    child: Text(stockDateLabel(dates[i], interval),
                        style: axisStyle));
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          // Imlec X'i bulur: en yakin tarih, tum seriler.
          distanceCalculator: (a, b) => (a.dx - b.dx).abs(),
          touchSpotThreshold: double.infinity,
          getTouchedSpotIndicator: (bar, idx) => [
            for (final _ in idx)
              TouchedSpotIndicatorData(
                FlLine(color: p.ink3, strokeWidth: 1),
                FlDotData(
                  getDotPainter: (spot, _, b, __) => FlDotCirclePainter(
                    radius: 4,
                    color: b.color ?? p.primary,
                    strokeWidth: 2,
                    strokeColor: p.surface,
                  ),
                ),
              ),
          ],
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => p.onSurface,
            tooltipBorderRadius: BorderRadius.circular(10),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            maxContentWidth: 220,
            getTooltipItems: (spots) {
              final sorted = [...spots]..sort((a, b) => b.y.compareTo(a.y));
              final order = {
                for (var i = 0; i < sorted.length; i++) sorted[i]: i
              };
              return [
                for (final sp in spots)
                  LineTooltipItem(
                    order[sp] == 0
                        ? '${stockDateTooltip(dates[sp.x.round()], interval)}\n'
                        : '',
                    context.type.micro.copyWith(
                        fontWeight: FontWeight.w400,
                        color: p.surface.withValues(alpha: 0.75)),
                    textAlign: TextAlign.left,
                    children: [
                      TextSpan(
                        text: '— ',
                        style: context.type.caption.copyWith(
                            color: sp.bar.color, fontWeight: FontWeight.w900),
                      ),
                      TextSpan(
                        text: qty(sp.y),
                        style: context.type.label.copyWith(
                            color: p.surface, fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text: '  ${series[sp.barIndex].label}',
                        style: context.type.caption
                            .copyWith(color: p.surface.withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
              ];
            },
          ),
        ),
        lineBarsData: [
          for (final s in series)
            LineChartBarData(
              spots: [
                for (var i = 0; i < s.values.length && i < n; i++)
                  FlSpot(i.toDouble(), s.values[i])
              ],
              color: colorOf(s),
              barWidth: 2,
              isCurved: false,
              isStrokeCapRound: true,
              // Tek noktali seri gorunsun diye nokta; aksi halde yalniz cizgi.
              dotData: FlDotData(show: n == 1),
            ),
        ],
      ),
      duration: Duration.zero,
    );
  }

  static double _niceStep(double raw) {
    if (raw <= 0) return 1;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final f = raw / mag;
    final nice = f <= 1 ? 1 : (f <= 2 ? 2 : (f <= 5 ? 5 : 10));
    return math.max(1, nice * mag);
  }

  static String _compact(double v) {
    final a = v.abs();
    if (a >= 1e6) return '${qty(v / 1e6)}M';
    if (a >= 1e4) return '${qty(v / 1e3)}B';
    return qty(v);
  }
}

/// Grafikte gosterilecek serileri secme sayfasi (arama + en fazla 8 secim).
class _SeriesFilterSheet extends StatefulWidget {
  const _SeriesFilterSheet(
      {required this.group, required this.series, required this.initial});
  final StockGroup group;
  final List<StockSeries> series;
  final Set<String> initial;

  @override
  State<_SeriesFilterSheet> createState() => _SeriesFilterSheetState();
}

class _SeriesFilterSheetState extends State<_SeriesFilterSheet> {
  late final Set<String> _sel = {...widget.initial};
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _q.text.trim().toLowerCase();
    final list = widget.series
        .where((s) => q.isEmpty || s.label.toLowerCase().contains(q))
        .toList();
    final full = _sel.length >= kMaxReportSeries;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: p.line2, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Row(children: [
              Expanded(
                child: Text(
                    context.l10n.warehousesReportPickTitle(
                        stockGroupLabel(context.l10n, widget.group)),
                    style: context.type.subtitle),
              ),
              Text('${_sel.length}/$kMaxReportSeries',
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w700, color: p.ink3)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.l10n.warehousesReportSearchHint,
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: p.surfaceAlt,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: list.length,
              itemBuilder: (_, i) {
                final s = list[i];
                final on = _sel.contains(s.key);
                return Material(
                    type: MaterialType.transparency,
                    child: CheckboxListTile(
                      value: on,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (!on && full)
                          ? null
                          : (v) => setState(() =>
                              v == true ? _sel.add(s.key) : _sel.remove(s.key)),
                      title: Text(s.label,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      secondary: Text(qty(s.current),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: p.ink2)),
                    ));
              },
            ),
          ),
          if (full)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                  context.l10n.warehousesReportMaxSeries(kMaxReportSeries),
                  style: context.type.caption),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, <String>{}),
                  child: Text(context.l10n.warehousesReportDefault),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, {..._sel}),
                  child: Text(context.l10n.warehousesReportApply),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
