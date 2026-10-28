/// Hesap aktarimi: brut tutarin komisyon ve nete ayrilmasi. API'deki
/// hesaplamanin (wallet/transfers_logic.go) aynisi; formda canli onizleme icin.
class TransferSplit {
  const TransferSplit(
      {required this.gross,
      required this.rate,
      required this.commission,
      required this.net});
  final double gross;

  /// Komisyon orani (%).
  final double rate;
  final double commission;
  final double net;

  /// Gecerli bir aktarim mi (pozitif tutar, komisyon brutten kucuk).
  bool get isValid =>
      gross > 0 &&
      commission >= 0 &&
      commission < gross &&
      rate >= 0 &&
      rate < 100;
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

/// [commission] verilirse (banka ekstresindeki gercek kesinti) o esas alinir
/// ve oran ondan hesaplanir; verilmezse brut * [rate] / 100.
TransferSplit splitTransfer(double gross,
    {double rate = 0, double? commission}) {
  gross = _round2(gross);
  final double com;
  var r = rate;
  if (commission != null) {
    com = _round2(commission);
    r = gross > 0 ? com / gross * 100 : 0;
  } else {
    com = _round2(gross * rate / 100);
  }
  return TransferSplit(
    gross: gross,
    rate: (r * 10000).roundToDouble() / 10000,
    commission: com,
    net: _round2(gross - com),
  );
}

/// 5 -> "5", 2.5 -> "2,5", 3.125 -> "3,125".
String rateText(num? r) {
  final v = (r ?? 0).toDouble();
  var s = v.toStringAsFixed(4);
  s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  return s.replaceAll('.', ',');
}
