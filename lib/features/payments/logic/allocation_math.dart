/// Tahsilat/odeme tutarinin acik taksitlere dagitimi (saf kurallar). API'deki
/// `convertAmount` / `fifoAllocations` / `planAllocations`'in
/// (wallet/payment_logic.go) aynisi; formda dagitim ve canli denetim icin.
///
/// Dagitim tutari taksitin (siparisin) para birimindedir. Kurlar 1 birimin TRY
/// karsiligidir: tahsilatta formdaki kur, taksitte siparisin dondurulmus kuru.
/// Kur 0 = bilinmiyor; o zaman farkli para birimine cevrim YAPILMAZ (null).
library;

import '../../../core/utils/format.dart';

double _round2(double v) => (v * 100).roundToDouble() / 100;

const _moneyEps = 0.005;

/// Bir para birimi ve TRY kuru (0 = bilinmiyor).
typedef MoneyUnit = ({String currency, double fx});

/// Dagitima aday taksit; [remaining] taksitin para birimindedir.
typedef OpenInstallment = ({MoneyUnit unit, double remaining});

/// API satirinin (acik taksit, cek/senet) para birimi ve kuru. Alan yoksa (eski
/// API) TRY icin 1, dovizde bilinmiyor; bos/gecersiz deger API'deki gibi 1.
MoneyUnit moneyUnitOf(Map<String, dynamic> row) {
  final currency = (row['currency'] ?? 'TRY').toString();
  final fx = parseNum(row['fx_rate_to_try']);
  if (fx == null) return (currency: currency, fx: currency == 'TRY' ? 1 : 0);
  return (currency: currency, fx: fx > 0 ? fx : 1);
}

/// Ciro edilecek senetlerin ortak para birimi ve kuru (API `endorsementFx` ile
/// ayni): her senet kendi kuruyla TRY'ye cevrilip toplanir, kur bu toplamin
/// tutara bolumudur (tutar agirlikli ortalama, 6 hane). Bir senedin kuru
/// bilinmiyorsa (eski API) ya da tutar yoksa kurlar farkliyken bilinmiyor (0).
MoneyUnit notesUnit(List<Map<String, dynamic>> notes) {
  final units = notes.map(moneyUnitOf).toList();
  final first = units.first;
  if (units.every((u) => u == first)) return first;
  if (units.any((u) => u.fx <= 0 || u.currency != first.currency)) {
    return (currency: first.currency, fx: 0);
  }
  var total = 0.0, tryTotal = 0.0;
  for (var i = 0; i < notes.length; i++) {
    final amount = parseNum(notes[i]['amount']);
    if (amount == null || amount <= 0) return (currency: first.currency, fx: 0);
    total += amount;
    tryTotal += amount * units[i].fx;
  }
  final rate = (_round2(tryTotal) / total * 1e6).roundToDouble() / 1e6;
  return (currency: first.currency, fx: rate);
}

/// Iki birim arasinda cevrim yapilabilir mi (ayni para biriminde kur gerekmez).
bool canConvert(MoneyUnit from, MoneyUnit to) =>
    from.currency == to.currency || (from.fx > 0 && to.fx > 0);

/// Yuvarlanmamis cevrim; kur bilinmiyorsa null.
double? convertMoney(double amount, MoneyUnit from, MoneyUnit to) {
  if (from.currency == to.currency) return amount;
  if (!canConvert(from, to)) return null;
  return amount * from.fx / to.fx;
}

/// [amount] (tahsilat para biriminde) tutarini listedeki sirayla (en eski vade
/// once) dagitir; sonuc her taksit icin kendi para biriminde tutar (0 = bos).
///
/// Kismi satirda kurus yuvarlamasi geri cevrildiginde kalani asacaksa satir bir
/// kurus asagi alinir (API toplam denetimi). Kuru bilinmeyen taksitte durulur:
/// sonrakilere gecmek vade sirasini bozardi, kalani API dogru kurla dagitir.
List<double> distributeAmount(
    double amount, MoneyUnit payment, List<OpenInstallment> installments) {
  final out = List<double>.filled(installments.length, 0);
  var left = _round2(amount);
  for (var i = 0; i < installments.length; i++) {
    if (left <= _moneyEps) break;
    final (:unit, :remaining) = installments[i];
    if (remaining <= _moneyEps) continue;
    if (!canConvert(payment, unit)) break;
    double inPayment(double v) => _round2(convertMoney(v, unit, payment)!);
    final all = inPayment(remaining);
    if (all <= left) {
      out[i] = _round2(remaining);
      left = _round2(left - all);
      continue;
    }
    var part = _round2(convertMoney(left, payment, unit)!);
    if (part > remaining) part = _round2(remaining);
    while (part > 0 && inPayment(part) > left + _moneyEps) {
      part = _round2(part - 0.01);
    }
    out[i] = part;
    break;
  }
  return out;
}

/// Girilen dagitimlarin ([amounts], taksit para biriminde) tahsilat para
/// birimindeki toplami. Dolu bir satirin kuru bilinmiyorsa null.
double? allocatedTotal(MoneyUnit payment, List<OpenInstallment> installments,
    List<double> amounts) {
  var total = 0.0;
  for (var i = 0; i < installments.length; i++) {
    if (amounts[i] <= 0) continue;
    final (:unit, :remaining) = installments[i];
    var v = _round2(amounts[i]);
    // API kalani en fazla 0,01 asan tutari kalana indirir.
    if (v > remaining && v <= remaining + 0.01) v = _round2(remaining);
    final converted = convertMoney(v, unit, payment);
    if (converted == null) return null;
    total += _round2(converted);
  }
  return total;
}

/// Dagitim toplami tutari asiyor mu (API ile ayni 0,01 tolerans).
bool allocationExceeds(double total, double amount) => total > amount + 0.01;
