import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../logic/kpi_format.dart';
import '../../../logic/kpi_layout.dart';
import 'kpi_def.dart';
import 'kpi_visuals.dart';

/// Kartlarda tekrar eden govde kaliplari.

/// Stat kartlari ({value, prev, series}): S -> deger + mini sutunlar,
/// W/L -> solda deger, sagda etiketli sutunlar.
Widget kStatBody(BuildContext c, KpiSize size, KpiData d,
    {required String Function(num) fmt, Color? color, String? extra}) {
  final delta = pctDelta(d.d('value'), d.d('prev'));
  final value = KpiValue(
    value: fmt(d.d('value')),
    delta: delta,
    caption: size == KpiSize.s
        ? periodLabel(d.period)
        : periodCompareLabel(d.period),
    size: size == KpiSize.s ? 22 : 26,
    color: color,
  );
  final cols = KpiColumns(
    values: d.seriesValues,
    labels: d.seriesLabels,
    showLabels: size != KpiSize.s,
    color: color,
  );
  if (size == KpiSize.s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      value,
      const SizedBox(height: 8),
      Expanded(child: cols),
    ]);
  }
  final p = c.palette;
  final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        value,
        if (extra != null) ...[
          const SizedBox(height: 6),
          Text(extra,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: p.ink2)),
        ],
      ]);
  if (size == KpiSize.l) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      left,
      const SizedBox(height: 12),
      Expanded(child: cols),
    ]);
  }
  return Row(children: [
    Expanded(flex: 5, child: left),
    const SizedBox(width: 12),
    Expanded(flex: 6, child: cols),
  ]);
}

/// Tek buyuk deger + alt yazi (S anlik kartlar).
Widget kBigBody(BuildContext c,
    {required String value, String? caption, Color? color, Widget? footer}) {
  return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        KpiValue(value: value, size: 26, color: color),
        if (caption != null) ...[
          const SizedBox(height: 4),
          Text(caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.palette.ink2)),
        ],
        if (footer != null) ...[const Spacer(), footer],
      ]);
}

/// Halka + aciklama satirlari.
Widget kDonutLegend(
    BuildContext c, KpiSize size, List<(String, double, String, Color)> rows,
    {Widget? center}) {
  final donut = KpiDonut(
    stroke: size == KpiSize.l ? 18 : 12,
    segments: [for (final r in rows) (r.$2, r.$4)],
    center: center,
  );
  final legend = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    for (final r in rows)
      KpiLegendRow(
          color: r.$4, label: r.$1, value: r.$3, dense: size != KpiSize.l),
  ]);
  if (size == KpiSize.l) {
    return Column(children: [
      Expanded(child: Center(child: donut)),
      const SizedBox(height: 10),
      legend,
    ]);
  }
  return Row(children: [
    donut,
    const SizedBox(width: 14),
    Expanded(child: legend),
  ]);
}

/// Donut ortasi: buyuk sayi + kucuk etiket.
Widget kCenter(BuildContext c, String value, String label) =>
    Column(mainAxisSize: MainAxisSize.min, children: [
      Text(value,
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: c.palette.onSurface)),
      Text(label, style: TextStyle(fontSize: 10, color: c.palette.ink3)),
    ]);

/// Satir listesi (ad, tutar, oran) -> bar listesi; W'de 3, L'de 6 satir.
Widget kRanked(KpiSize size, List<Map<String, dynamic>> items,
    {required String nameKey,
    required String valueKey,
    required String Function(num) fmt}) {
  if (items.isEmpty) return const KpiEmpty(text: 'Bu dönemde kayıt yok');
  final mx = items
      .map((e) => kd(e[valueKey]))
      .fold<double>(0, (a, b) => a > b ? a : b);
  return KpiBarList(
    dense: size != KpiSize.l,
    max: size == KpiSize.l ? 6 : 3,
    rows: [
      for (final e in items)
        (
          '${e[nameKey] ?? '—'}',
          fmt(kd(e[valueKey])),
          mx <= 0 ? 0 : kd(e[valueKey]) / mx
        ),
    ],
  );
}

/// Iki kucuk deger yan yana.
Widget kMiniRow(List<KpiMini> minis) => Row(children: [
      for (var i = 0; i < minis.length; i++) ...[
        if (i > 0) const SizedBox(width: 12),
        Expanded(child: minis[i]),
      ],
    ]);

/// Dar kartta halka ortada, altinda tek satir aciklama.
Widget kRingSmall(BuildContext c, Widget ring, String caption) =>
    Column(children: [
      Expanded(child: Center(child: ring)),
      const SizedBox(height: 4),
      Text(caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: c.palette.ink2)),
    ]);
