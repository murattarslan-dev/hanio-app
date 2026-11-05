/// Siparis/teklif odeme takvimi: tek cekim ya da vadeli taksitler.
///
/// Kurallar:
/// - Tek cekim: tek taksit; vade varsayilan siparis tarihi (sabit +1 ay yok).
/// - Vadeli: ilk odeme tarihi secilir (varsayilan siparis tarihi + 1 ay);
///   sonraki taksitler her ay AYNI GUNE duser. Ay o gune sahip degilse ayin
///   son gunu (31 Ocak -> 28/29 Subat).
/// - Her taksitin tarihi ve tutari elle degistirilebilir. Elle girilmeyen
///   tutarlar kalani esit paylasir; kurus farki son otomatik taksite.
library;

import '../../../l10n/l10n.dart';

enum PayMode { single, installments }

class PlanEntry {
  const PlanEntry(
      {required this.no,
      required this.due,
      required this.amount,
      this.customDate = false,
      this.customAmount = false});
  final int no;
  final DateTime due;
  final double amount;
  final bool customDate;
  final bool customAmount;
}

class PaymentPlan {
  const PaymentPlan({
    required this.mode,
    required this.orderDate,
    required this.total,
    this.count = 3,
    this.firstDue,
    this.dueOverrides = const {},
    this.amountOverrides = const {},
  });

  final PayMode mode;
  final DateTime orderDate;
  final double total;

  /// Vadeli taksit sayisi (tek cekimde yok sayilir).
  final int count;

  /// Kullanicinin sectigi ilk vade; null = varsayilan.
  final DateTime? firstDue;

  /// Taksit sirasi (0'dan) -> elle secilen vade / tutar.
  final Map<int, DateTime> dueOverrides;
  final Map<int, double> amountOverrides;

  int get n => mode == PayMode.single ? 1 : (count < 1 ? 1 : count);

  /// Ilk vade: secilmisse o, degilse tek cekimde siparis tarihi, vadelide +1 ay.
  DateTime get defaultFirstDue =>
      mode == PayMode.single ? _day(orderDate) : addMonths(orderDate, 1);
  DateTime get effectiveFirstDue => _day(firstDue ?? defaultFirstDue);

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// [d]'ye [months] ay ekler; gun o ayda yoksa ayin son gunu.
  static DateTime addMonths(DateTime d, int months) {
    final y = d.year + ((d.month - 1 + months) ~/ 12);
    final m = (d.month - 1 + months) % 12 + 1;
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, d.day > last ? last : d.day);
  }

  static double _r2(double v) => double.parse(v.toStringAsFixed(2));

  List<PlanEntry> get entries {
    final count = n;
    final first = effectiveFirstDue;
    // Tutar: tek cekimde hep toplam; vadelide elle girilmeyenler kalani paylasir.
    final fixed = mode == PayMode.single
        ? const <int, double>{}
        : {
            for (final e in amountOverrides.entries)
              if (e.key < count) e.key: e.value
          };
    final free = [
      for (var i = 0; i < count; i++)
        if (!fixed.containsKey(i)) i
    ];
    final rest = total - fixed.values.fold(0.0, (s, v) => s + v);
    final per = free.isEmpty ? 0.0 : _r2(rest / free.length);
    final amounts = List<double>.filled(count, 0);
    for (var i = 0; i < count; i++) {
      amounts[i] = fixed[i] ?? per;
    }
    if (free.isNotEmpty) {
      // Kurus farki son otomatik taksite.
      amounts[free.last] = _r2(rest - per * (free.length - 1));
    }
    return [
      for (var i = 0; i < count; i++)
        PlanEntry(
          no: i + 1,
          due: _day(dueOverrides[i] ?? addMonths(first, i)),
          amount: amounts[i],
          customDate: dueOverrides.containsKey(i),
          customAmount: fixed.containsKey(i),
        ),
    ];
  }

  double get scheduledTotal => entries.fold(0.0, (s, e) => s + e.amount);

  /// Taksit toplami genel toplamla kurusu kurusuna tutuyor mu?
  bool get balanced => (scheduledTotal - total).abs() < 0.005;

  /// Hata mesaji; sorun yoksa null.
  String? get error {
    final list = entries;
    if (list.any((e) => e.amount < 0)) {
      return l10nCurrent.ordersPlanErrorExceeds;
    }
    if (!balanced) return l10nCurrent.ordersPlanErrorUnbalanced;
    for (var i = 1; i < list.length; i++) {
      if (list[i].due.isBefore(list[i - 1].due)) {
        return l10nCurrent.ordersPlanErrorDateOrder(list[i].no);
      }
    }
    return null;
  }
}
