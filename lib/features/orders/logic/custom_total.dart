/// Ozel toplam (genel / fatura alti iskonto). API `order/custom_total_logic.go`
/// ile AYNI kural ve ayni test vektorleri (test/features/orders/custom_total_test.dart);
/// API kaynak dogrudur, app yalniz onizler ve dogrular.
///
/// Kullanici siparis toplamini elle yazar (KDV dahil ya da haric). Hesaplanan
/// toplam ile yazilan arasindaki fark TEK bir genel iskonto olur ve kalemlere
/// matrahlari oraninda dagitilir. Kalemin birim fiyati / satir iskontosu
/// degismez; KDV dahil hedefte farkli KDV oranlarinda da genel toplam yazilan
/// tutara kurusu kurusuna esit olur (yuvarlama artigi en buyuk kaleme).
library;

/// Dagitima giren kalem: satir iskontosu sonrasi matrah (KDV haric) ve KDV %.
class DiscLine {
  const DiscLine(this.base, this.taxRate);
  final double base;
  final double taxRate;
}

enum CustomTotalIssue { invalid, tooHigh }

class CustomTotalResult {
  const CustomTotalResult({this.shares, this.issue});

  /// Kalem paylari (KDV haric, 4 hane); null = iskonto yok.
  final List<double>? shares;
  final CustomTotalIssue? issue;

  double get discount => shares == null ? 0 : discountTotal(shares!);
}

/// Go `math.Round` ile ayni: yarim degerler sifirdan uzaga.
double _round(double v, int f) => (v * f).roundToDouble() / f;
double round2(double v) => _round(v, 100);
double round4(double v) => _round(v, 10000);

/// Paylar dusulmus matrah toplami (KDV haric) ve KDV dahil toplam.
({double net, double gross}) lineTotals(List<DiscLine> lines,
    [List<double>? shares]) {
  var net = 0.0, gross = 0.0;
  for (var i = 0; i < lines.length; i++) {
    var b = lines[i].base;
    if (shares != null) b -= shares[i];
    net += b;
    gross += b * (1 + lines[i].taxRate / 100);
  }
  return (net: net, gross: gross);
}

/// Genel iskontoyu kalemlere dagitir. [target]: yazilan toplam (kurusa
/// yuvarlanir); [inclVat]: hedef KDV dahil mi.
CustomTotalResult allocateGeneralDiscount(
    List<DiscLine> lines, double target, bool inclVat) {
  final t = round2(target);
  if (t <= 0) return const CustomTotalResult(issue: CustomTotalIssue.invalid);
  final tot = lineTotals(lines);
  final net = tot.net;
  final current = inclVat ? tot.gross : net;
  if (t > round2(current)) {
    return const CustomTotalResult(issue: CustomTotalIssue.tooHigh);
  }
  if ((current - t).abs() < 0.005 || net <= 0) {
    return const CustomTotalResult();
  }
  var d = net - t;
  if (inclVat) {
    var taxSum = 0.0;
    for (final l in lines) {
      taxSum += l.base * l.taxRate / 100;
    }
    d = (tot.gross - t) / (1 + taxSum / net);
  }
  final shares = List<double>.filled(lines.length, 0);
  var big = -1;
  for (var i = 0; i < lines.length; i++) {
    final l = lines[i];
    if (l.base <= 0) continue;
    shares[i] = round4(d * l.base / net);
    if (big < 0 || l.base > lines[big].base) big = i;
  }
  for (var k = 0; k < 3; k++) {
    final r = lineTotals(lines, shares);
    var got = r.net;
    var div = 1.0;
    if (inclVat) {
      got = r.gross;
      div = 1 + lines[big].taxRate / 100;
    }
    final diff = got - t;
    if (diff.abs() < 0.00005) break;
    final v = round4(shares[big] + diff / div);
    shares[big] = v < 0 ? 0 : (v > lines[big].base ? lines[big].base : v);
  }
  return CustomTotalResult(shares: shares);
}

/// Genel iskonto tutari (paylarin toplami, 4 hane).
double discountTotal(List<double> shares) =>
    round4(shares.fold(0.0, (s, v) => s + v));

/// Payli kalemlerden, birim net fiyati maliyetin altina dusenlerin sirasi.
/// [netUnits]: kalem basina (genel iskonto sonrasi) KDV haric birim fiyat;
/// [costs]: ayni para birimine cevrilmis birim maliyet (null = bilinmiyor).
List<int> belowCostLines(List<double> netUnits, List<double?> costs) => [
      for (var i = 0; i < netUnits.length; i++)
        if (costs[i] != null &&
            costs[i]! > 0 &&
            netUnits[i] < costs[i]! - 0.00005)
          i,
    ];
