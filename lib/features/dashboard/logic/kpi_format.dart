/// KPI kartlarinda kullanilan saf bicimlendirme ve donem yardimcilari.
library;

import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Dar kartlar icin kisa tutar: 9.850 -> "9.850 TRY", 12.340 -> "12,3 B TRY",
/// 1.234.567 -> "1,23 Mn TRY", 2.500.000.000 -> "2,5 Mr TRY". [symbol] TRY disi
/// para birimleri icin (ör. "USD"). TL simgesi kullanilmaz: Figtree fontunda
/// yok, mobilde kutu olarak cikar.
String moneyShort(num? v, {String symbol = 'TRY'}) {
  final d = (v ?? 0).toDouble();
  final a = d.abs();
  final sign = d < 0 ? '-' : '';
  String dec(double x, int digits) {
    var s = x.toStringAsFixed(digits);
    if (s.contains('.')) {
      s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return s.replaceAll('.', ',');
  }

  final l = l10nCurrent;
  if (a < 10000) return '$sign${qty(a.round())} $symbol';
  if (a < 1e6) {
    return '$sign${dec(a / 1e3, 1)} ${l.dashboardUnitThousand} $symbol';
  }
  if (a < 1e9) {
    return '$sign${dec(a / 1e6, 2)} ${l.dashboardUnitMillion} $symbol';
  }
  return '$sign${dec(a / 1e9, 2)} ${l.dashboardUnitBillion} $symbol';
}

/// Para birimi koduna gore kisa tutar (bos -> TRY).
String moneyShortCur(num? v, String? currency) => moneyShort(v,
    symbol: currency == null || currency.isEmpty ? 'TRY' : currency);

/// Kisa sayi: 12.400 -> "12,4 B", 980 -> "980".
String numShort(num? v) {
  final s = moneyShort(v, symbol: '');
  return s.trimRight();
}

/// ISO tarih -> "15 Eki" (yerel saat). Gecersizse bos.
String shortDate(Object? iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  return '${d.day} ${l10nCurrent.calendarMonthShort('${d.month}')}';
}

/// ISO tarihten bugune gecen tam gun (gelecek icin negatif).
int daysSince(Object? iso, {DateTime? now}) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return 0;
  final n = now ?? DateTime.now();
  return DateTime(n.year, n.month, n.day)
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
}

/// Onceki doneme gore yuzde degisim. Onceki 0 ise (karsilastirma anlamsiz) null.
/// Donus: ("+%12", artis mi).
(String, bool)? pctDelta(num? value, num? prev) {
  final v = (value ?? 0).toDouble();
  final p = (prev ?? 0).toDouble();
  if (p == 0) return null;
  final pct = (v - p) / p.abs() * 100;
  final up = pct >= 0;
  final r = pct.abs().round();
  return ('${up ? '+' : '-'}%$r', up);
}

/// Oran (0..1) -> "%42".
String pct(num? f) => '%${(((f ?? 0).toDouble()) * 100).round()}';

/// Donem etiketleri (genel filtre: today | month | year).
String periodLabel(String period) => switch (period) {
      'today' => l10nCurrent.dashboardPeriodToday,
      'year' => l10nCurrent.dashboardPeriodLabelYear,
      _ => l10nCurrent.dashboardPeriodLabelMonth,
    };

String periodCompareLabel(String period) => switch (period) {
      'today' => l10nCurrent.dashboardCompareToday,
      'year' => l10nCurrent.dashboardCompareYear,
      _ => l10nCurrent.dashboardCompareMonth,
    };

/// Kova degerlerinden kumulatif seri (trend cizgisi icin).
List<double> cumulative(List<double> v) {
  var acc = 0.0;
  return [for (final x in v) acc += x];
}

/// Turkce buyuk harf: "ziyaret" -> "ZİYARET", "kısmi" -> "KISMİ"
/// (Dart'in toUpperCase'i i -> I yapar). Etkin dil Turkce degilse duz
/// toUpperCase (ingilizcede "income" -> "INCOME").
String trUpper(String s) => l10nCurrent.localeName.startsWith('tr')
    ? s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase()
    : s.toUpperCase();

/// En cok satanlar notu: "12 satış · 2 iade" (iade yoksa yalniz satis).
String soldReturnedNote(num sold, num returned) {
  final l = l10nCurrent;
  return returned > 0
      ? l.dashboardSoldReturnedNote(qty(sold), qty(returned))
      : l.dashboardSoldNote(qty(sold));
}
