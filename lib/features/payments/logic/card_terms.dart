import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Kart taksit komisyon kurallari (API `wallet/card_logic.go` ile ayni). App
/// yalniz onizleme yapar; kayitta oran ve vade API'de hesaplanir.

const maxCardInstallments = 36;

class PosRate {
  const PosRate(
      {required this.installments,
      this.commissionRate = 0,
      this.maturityDays = 0});

  final int installments;
  final double commissionRate; // %
  final int maturityDays; // bloke

  factory PosRate.fromJson(Map<String, dynamic> j) => PosRate(
        installments: (j['installments'] as num?)?.toInt() ?? 1,
        commissionRate: parseNum(j['commission_rate']) ?? 0,
        maturityDays: (j['maturity_days'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'installments': installments,
        'commission_rate': commissionRate,
        'maturity_days': maturityDays,
      };
}

/// Secilebilir taksitler: tablo bossa yalniz tek cekim.
List<int> cardInstallmentOptions(List<PosRate> rates) => rates.isEmpty
    ? const [1]
    : ([for (final r in rates) r.installments]..sort());

class CardPreview {
  const CardPreview(
      {required this.installments,
      required this.rate,
      required this.commission,
      required this.net,
      required this.valueDate});
  final int installments;
  final double rate;
  final double commission;
  final double net;
  final DateTime valueDate;
}

double _r2(double v) => (v * 100).roundToDouble() / 100;

/// Kartla tahsilat onizlemesi. Tanimsiz taksitte null (API 400 doner).
/// [rateOverride] / [daysOverride]: formda elle degistirilen vade farki (%) ve
/// vade (gun); verilmeyen tablodan gelir (API `cardTermsWith` ile ayni).
CardPreview? cardPreview({
  required List<PosRate> rates,
  required int installments,
  required double accountRate,
  required int accountDays,
  required double amount,
  required DateTime date,
  double? rateOverride,
  int? daysOverride,
}) {
  final n = installments <= 0 ? 1 : installments;
  var rate = accountRate;
  var days = accountDays;
  if (rateOverride != null || daysOverride != null) {
    if (n > maxCardInstallments) return null;
    for (final r in rates) {
      if (r.installments == n) {
        rate = r.commissionRate;
        days = r.maturityDays;
        break;
      }
    }
    rate = rateOverride ?? rate;
    days = daysOverride ?? days;
  } else if (rates.isNotEmpty) {
    final hit = rates.where((r) => r.installments == n);
    if (hit.isEmpty) return null;
    rate = hit.first.commissionRate;
    days = hit.first.maturityDays;
  } else if (n != 1) {
    return null;
  }
  final com = _r2(amount * rate / 100);
  return CardPreview(
    installments: n,
    rate: rate,
    commission: com,
    net: _r2(amount - com),
    valueDate: DateTime(date.year, date.month, date.day + days),
  );
}

/// Tablo dogrulamasi (API ile ayni). Hata metni ya da null.
String? validatePosRates(List<PosRate> rows) {
  final seen = <int>{};
  for (final r in rows) {
    if (r.installments < 1 || r.installments > maxCardInstallments) {
      return l10nCurrent.paymentsPosRatesInstallmentRange(maxCardInstallments);
    }
    if (!seen.add(r.installments)) {
      return l10nCurrent.paymentsPosRatesInstallmentDuplicate(r.installments);
    }
    if (r.commissionRate < 0 || r.commissionRate >= 100) {
      return l10nCurrent.paymentsPosRatesCommissionRange;
    }
    if (r.maturityDays < 0 || r.maturityDays > 365) {
      return l10nCurrent.paymentsPosRatesBlockedRange;
    }
  }
  return null;
}

/// "Tek çekim" / "3 taksit".
String installmentLabel(int n) => n <= 1
    ? l10nCurrent.paymentsSingleShotTitle
    : l10nCurrent.paymentsInstallments(n);
