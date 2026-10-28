/// Depo raporu: GET /warehouses/:id/stock-history yaniti.
/// Her seri bir urun, kategori ya da markanin zamana gore stok miktaridir.
library;

import '../../../core/utils/format.dart';

/// Gruplama: urun | kategori | marka (API `group` parametresi).
enum StockGroup {
  product('product', 'Ürün'),
  category('category', 'Kategori'),
  brand('brand', 'Marka');

  const StockGroup(this.api, this.label);
  final String api;
  final String label;
}

/// Zaman araligi (son N gun). Dilim (gun/hafta/ay) API'de otomatik secilir.
enum StockRange {
  d30(30, '30 gün'),
  d90(90, '90 gün'),
  y1(365, '12 ay');

  const StockRange(this.days, this.label);
  final int days;
  final String label;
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

const _months = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara'
];

/// Eksen/ipucu etiketi: aylik dilimde "Eki 26", digerlerinde "11 Eki".
String stockDateLabel(DateTime d, String interval) => interval == 'month'
    ? '${_months[d.month - 1]} ${d.year % 100}'
    : '${d.day} ${_months[d.month - 1]}';
