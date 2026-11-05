/// Depo raporu: GET /warehouses/:id/stock-history yaniti.
/// Her seri bir urun, kategori ya da markanin zamana gore stok miktaridir.
library;

import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Gruplama: urun | kategori | marka (API `group` parametresi).
enum StockGroup {
  product('product'),
  category('category'),
  brand('brand');

  const StockGroup(this.api);
  final String api;

  String get label => switch (this) {
        StockGroup.product => l10nCurrent.warehousesReportGroupProduct,
        StockGroup.category => l10nCurrent.warehousesReportGroupCategory,
        StockGroup.brand => l10nCurrent.warehousesReportGroupBrand,
      };
}

/// Zaman araligi (son N gun). Dilim (gun/hafta/ay) API'de otomatik secilir.
enum StockRange {
  d30(30),
  d90(90),
  y1(365);

  const StockRange(this.days);
  final int days;

  String get label => switch (this) {
        StockRange.d30 => l10nCurrent.warehousesReportRange30,
        StockRange.d90 => l10nCurrent.warehousesReportRange90,
        StockRange.y1 => l10nCurrent.warehousesReportRange1y,
      };
}

class StockSeries {
  const StockSeries(
      {required this.key,
      required this.label,
      required this.values,
      required this.current});

  /// Urun id'si, kategori ya da marka adi ("" = kategorisiz/markasiz).
  final String key;
  final String label;
  final List<double> values;
  final double current;

  factory StockSeries.fromJson(Map<String, dynamic> j) => StockSeries(
        key: (j['key'] ?? '').toString(),
        label: (j['label'] ?? '').toString(),
        values: [
          for (final v in (j['values'] as List?) ?? const []) parseNum(v) ?? 0
        ],
        current: parseNum(j['current']) ?? 0,
      );
}

class StockHistory {
  const StockHistory(
      {required this.interval, required this.dates, required this.series});

  /// day | week | month
  final String interval;
  final List<DateTime> dates;

  /// Guncel miktara gore azalan sirali (API).
  final List<StockSeries> series;

  static const empty = StockHistory(interval: 'day', dates: [], series: []);

  factory StockHistory.fromJson(Map<String, dynamic> j) => StockHistory(
        interval: (j['interval'] ?? 'day').toString(),
        dates: [
          for (final d in (j['dates'] as List?) ?? const [])
            if (DateTime.tryParse('$d') != null) DateTime.parse('$d'),
        ],
        series: [
          for (final s in (j['series'] as List?) ?? const [])
            if (s is Map) StockSeries.fromJson(Map<String, dynamic>.from(s)),
        ],
      );
}

/// Grafik EKSENI etiketi (dar alan icin kisa bicim; docs/terimler.md'deki
/// `dayText` kurali eksen tiklerine uygulanmaz): aylik dilimde "Eki 26",
/// digerlerinde "5 Eki". Ipucu metni icin [stockDateTooltip].
String stockDateLabel(DateTime d, String interval) {
  final l = l10nCurrent;
  final m = l.warehousesMonthShort('${d.month}');
  return interval == 'month'
      ? l.warehousesChartAxisMonth(m, '${d.year % 100}'.padLeft(2, '0'))
      : l.warehousesChartAxisDay(d.day, m);
}

/// Grafik ipucu (tooltip) tarihi: gun/hafta diliminde `dayText`
/// (28.10.2026), aylik dilimde ay etiketi ("Eki 26").
String stockDateTooltip(DateTime d, String interval) =>
    interval == 'month' ? stockDateLabel(d, interval) : dayText(d);
