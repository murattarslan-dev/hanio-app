import '../../../core/utils/barcode.dart';
import '../../../l10n/l10n.dart';
import 'stock_lots.dart';

/// Giris belgesinde bir urunun parti/seri satiri.
class ReceiptLot {
  ReceiptLot(
      {this.lotNo = '',
      this.serialNo = '',
      this.quantity = 1,
      this.expiry,
      this.production});

  String lotNo;
  String serialNo;
  double quantity;
  DateTime? expiry;
  DateTime? production;

  Map<String, dynamic> toJson() => {
        if (lotNo.trim().isNotEmpty) 'lot_no': lotNo.trim(),
        if (serialNo.trim().isNotEmpty) 'serial_no': serialNo.trim(),
        'quantity': quantity,
        if (expiry != null) 'expiry_date': dayParam(expiry!),
        if (production != null) 'production_date': dayParam(production!),
      };
}

/// Giris belgesi satiri: urun + miktar + maliyet + partiler.
class ReceiptLine {
  ReceiptLine({required this.product, this.quantity = 0, this.unitCost});

  final Map<String, dynamic> product;
  double quantity;
  double? unitCost;
  final List<ReceiptLot> lots = [];

  String get productId => '${product['id']}';
  String get tracking => '${product['tracking'] ?? 'none'}';
  bool get tracked => tracking == 'lot' || tracking == 'serial';
  bool get requiresExpiry => product['requires_expiry'] == true;

  double get lotTotal => lots.fold(0.0, (s, l) => s + l.quantity);

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'quantity': quantity,
        if (unitCost != null) 'unit_cost': unitCost,
        if (tracked && lots.isNotEmpty)
          'lots': [for (final l in lots) l.toJson()],
      };
}

/// Satirin gonderilmeden once kontrolu (API ile ayni kurallar). Hata yoksa null.
String? validateReceiptLine(ReceiptLine l) {
  final t = l10nCurrent;
  final name = '${l.product['name'] ?? t.stockProductFallback}';
  if (l.quantity <= 0) return t.stockReceiptLineEnterQty(name);
  if (!l.tracked) return null;
  if (l.tracking == 'serial' && l.quantity != l.quantity.truncateToDouble()) {
    return t.stockReceiptLineSerialWhole(name);
  }
  final seen = <String>{};
  for (final x in l.lots) {
    if (l.tracking == 'serial') {
      if (x.serialNo.trim().isEmpty) return t.stockReceiptLineSerialEmpty(name);
      if (!seen.add(x.serialNo.trim())) {
        return t.stockReceiptLineSerialRepeated(name, x.serialNo.trim());
      }
    } else {
      if (x.lotNo.trim().isEmpty) return t.stockReceiptLineLotEmpty(name);
      if (x.quantity <= 0) return t.stockReceiptLineLotEnterQty(name, x.lotNo);
    }
    if (l.requiresExpiry && x.expiry == null) {
      return t.stockReceiptLineExpiryRequired(
          name, x.serialNo.isNotEmpty ? x.serialNo : x.lotNo);
    }
  }
  if (l.lotTotal > l.quantity + 0.00005) {
    return t.stockReceiptLineOverQty(name, '${l.lotTotal}', '${l.quantity}');
  }
  return null;
}

/// Okutma reddedildiginde (ayni seri ikinci kez) mesajin oneki (etkin dilde;
/// seri no yer tutucusu metnin sonundadir).
String get receiptScanDuplicate => l10nCurrent.stockScanSerialDuplicate('');

/// [applyReceiptScan] mesaji bir hata mi (satira bir sey islenmedi)?
bool isReceiptScanError(String msg) => msg.startsWith(receiptScanDuplicate);

/// Okutulan GS1 kodunu (GTIN eslesmesi cagiran tarafindan yapilir) urunun
/// satirina isler: satir yoksa eklenir; seri modunda seri no eklenir ve
/// miktar seri sayisina cikar; lot modunda ayni lot +1, yeni lot yeni satir.
/// Takipsiz urunde miktar 1 artar. Donus: kullaniciya gosterilecek mesaj.
String applyReceiptScan(
    List<ReceiptLine> lines, Map<String, dynamic> product, Gs1Data? gs1) {
  final id = '${product['id']}';
  var line = lines.where((l) => l.productId == id).firstOrNull;
  final isNew = line == null;
  line ??= ReceiptLine(product: product);
  final t = l10nCurrent;
  final name = '${product['name'] ?? t.stockProductFallback}';
  String msg;
  switch (line.tracking) {
    case 'serial':
      final s = gs1?.serial;
      if (s == null || s.isEmpty) {
        msg = t.stockScanNoSerialInCode(name);
        line.quantity += 1;
        break;
      }
      if (line.lots.any((x) => x.serialNo == s)) {
        return t.stockScanSerialDuplicate(s);
      }
      line.lots.add(ReceiptLot(
          serialNo: s,
          lotNo: gs1?.lot ?? '',
          expiry: gs1?.expiry,
          production: gs1?.production));
      if (line.quantity < line.lots.length) {
        line.quantity = line.lots.length.toDouble();
      }
      msg = t.stockScanSerialAdded(name, s);
    case 'lot':
      final lot = gs1?.lot;
      line.quantity += 1;
      if (lot == null || lot.isEmpty) {
        msg = t.stockScanNoLotInCode(name);
        break;
      }
      final ex = line.lots.where((x) => x.lotNo == lot).firstOrNull;
      if (ex != null) {
        ex.quantity += 1;
        ex.expiry ??= gs1?.expiry;
      } else {
        line.lots.add(ReceiptLot(
            lotNo: lot,
            quantity: 1,
            expiry: gs1?.expiry,
            production: gs1?.production));
      }
      msg = t.stockScanLotAdded(name, lot) +
          (gs1?.expiry != null
              ? t.stockScanExpirySuffix(dayLabel(gs1!.expiry))
              : '');
    default:
      line.quantity += 1;
      msg = t.stockScanPlusOne(name);
  }
  if (isNew) lines.add(line);
  return msg;
}
