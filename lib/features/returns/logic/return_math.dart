/// Iade/degisim formlarinin hesaplari (API'deki order/returns_logic.go ile ayni
/// kurallar; sunucu yine dogrular). Tutarlar KDV dahil, iade para biriminde.
library;

import 'dart:math' as math;

import '../../../core/utils/barcode.dart';
import '../../../l10n/l10n.dart';

double round2(double v) => (v * 100).roundToDouble() / 100;

/// KDV haric birim fiyat x miktar + KDV.
double lineGross(double unitNet, double qty, double taxRate) =>
    round2(unitNet * qty * (1 + taxRate / 100));

/// Iade satiri (in: musteriden alinan, out: musteriye verilen).
class ReturnLineValue {
  const ReturnLineValue({required this.out, required this.total});
  final bool out;
  final double total;
}

class ReturnTotals {
  const ReturnTotals(this.returned, this.given);

  /// Musteriden geri alinanlarin degeri.
  final double returned;

  /// Degisimde musteriye verilenlerin degeri.
  final double given;

  /// Verilen - alinan: pozitifse musteri oder, negatifse musteriye iade.
  double get net => round2(given - returned);
}

ReturnTotals returnTotals(Iterable<ReturnLineValue> lines) {
  var r = 0.0, g = 0.0;
  for (final l in lines) {
    if (l.out) {
      g += l.total;
    } else {
      r += l.total;
    }
  }
  return ReturnTotals(round2(r), round2(g));
}

/// Musteriye iade edilen tutarin siparisin acik borcundan dusulecek kismi.
double orderCreditPreview(double net, double openAmount) =>
    net < 0 ? round2(math.min(-net, math.max(0, openAmount))) : 0;

/// Kasadan islenebilecek en yuksek tutar: iadede borctan dusulemeyen kisim,
/// musteri oderse farkin tamami.
double maxSettle(double net, double orderCredit) {
  if (net < 0) return math.max(0, round2(-net - orderCredit));
  return round2(net);
}

/// Iade miktari hatasi (null = gecerli).
String? qtyError(double qty, double returnable) {
  if (qty < 0) return l10nCurrent.returnsQtyNegative;
  if (qty > returnable + 0.00005) {
    return l10nCurrent.returnsQtyMax(_n(returnable));
  }
  return null;
}

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// Seri/lot alani metninden API listesi. Seri: virgul/bosluk/satirla ayrilmis
/// numaralar (her biri 1 adet). Lot: tek lot no, tum miktar. Takipsiz: bos.
List<Map<String, dynamic>> serialsFromText(
    String text, String tracking, double qty) {
  final t = text.trim();
  if (t.isEmpty) return const [];
  switch (tracking) {
    case 'serial':
      return [
        for (final s in t.split(RegExp(r'[,;\s]+')))
          if (s.isNotEmpty) {'serial_no': s},
      ];
    case 'lot':
      return [
        {'lot_no': t, 'quantity': qty},
      ];
  }
  return const [];
}

/// Fiyati baska para birimine cevirir ([rates]: 1 birim = x TRY). Kur yoksa
/// donusturulemez (null).
double? convertPrice(
    double price, String from, String to, Map<String, double> rates) {
  if (from == to) return price;
  double? toTry(String c) =>
      c == 'TRY' ? 1 : (rates[c] != null && rates[c]! > 0 ? rates[c] : null);
  final a = toTry(from), b = toTry(to);
  if (a == null || b == null) return null;
  return price * a / b;
}

Map<String, String> get returnKindLabels => {
      'return': l10nCurrent.returnsFilterReturn,
      'exchange': l10nCurrent.returnsFilterExchange,
    };

/// Kaydin etiketi: satis iadesi "İade", alis iadesi "Alış iadesi", degisim.
String returnLabel(Map<String, dynamic> r) => r['direction'] == 'purchase'
    ? l10nCurrent.returnsFilterPurchase
    : (returnKindLabels['${r['kind']}'] ?? '${r['kind'] ?? ''}');
const returnReasons = [
  'Hatalı / arızalı',
  'Yanlış ürün',
  'Müşteri vazgeçti',
  'Son kullanma tarihi',
  'Diğer'
];
Map<String, String> get settleMethodLabels => {
      'cash': l10nCurrent.returnsSettleCash,
      'eft': l10nCurrent.returnsSettleEft,
      'credit_card': l10nCurrent.returnsSettleCard,
    };

/// Okutulan koddan seri/lot degeri: GS1 ise (21) seri ya da (10) parti,
/// degilse kodun kendisi.
String scannedTrackingValue(String code, String tracking) {
  final g = parseGs1(code);
  final v = tracking == 'serial' ? g?.serial : g?.lot;
  return (v ?? code).trim();
}

/// Okutulan seri numarasini virgullu listeye ekler. Ayni seri zaten varsa
/// metin degismez ve hata mesaji doner.
({String text, String? error}) appendSerial(String text, String serial) {
  final s = serial.trim();
  if (s.isEmpty) return (text: text, error: l10nCurrent.returnsScanNoSerial);
  final list = [
    for (final x in text.split(RegExp(r'[,;\s]+')))
      if (x.isNotEmpty) x
  ];
  if (list.contains(s)) {
    return (text: text, error: l10nCurrent.returnsScanSerialDuplicate(s));
  }
  return (text: [...list, s].join(', '), error: null);
}
