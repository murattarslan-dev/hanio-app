import '../../../core/utils/barcode.dart';

/// Sayim satiri farki (sayilan - beklenen); sayilmadiysa null.
double? countDiff(Map<String, dynamic> line) {
  final c = line['counted'];
  if (c is! num) return null;
  final e = (line['expected'] as num?)?.toDouble() ?? 0;
  return ((c.toDouble() - e) * 10000).roundToDouble() / 10000;
}

/// Sayim ozeti: satir, sayilan, farkli satir sayisi ve net fark.
({int lines, int counted, int diffs, double net}) countSummary(
    List<Map<String, dynamic>> lines) {
  var counted = 0, diffs = 0;
  var net = 0.0;
  for (final l in lines) {
    final d = countDiff(l);
    if (d == null) continue;
    counted++;
    if (d != 0) {
      diffs++;
      net += d;
    }
  }
  return (lines: lines.length, counted: counted, diffs: diffs, net: net);
}

/// Sayim satirinin arama eslesmesi (urun adi, stok kodu, barkod, lot).
bool countLineMatches(Map<String, dynamic> l, String q) {
  final t = q.trim().toLowerCase();
  if (t.isEmpty) return true;
  return [l['product_name'], l['product_sku'], l['barcode'], l['lot_no']]
      .any((v) => '${v ?? ''}'.toLowerCase().contains(t));
}

/// Farki olup nedeni secilmemis satirlar (tamamlarken API bunlari "sayim
/// farki" olarak isler; kullaniciya once gosterilir).
List<Map<String, dynamic>> countLinesMissingReason(
        List<Map<String, dynamic>> lines) =>
    [
      for (final l in lines)
        if ((countDiff(l) ?? 0) != 0 && '${l['reason'] ?? ''}'.trim().isEmpty) l
    ];

/// Okutulan kodun sayimdaki aday satirlari. Urun barkodu (GS1 ise GTIN)
/// eslesmeli; kodda parti varsa yalniz o partinin satiri, yoksa urunun tum
/// satirlari doner. Bos liste: sayimda yok (yeni satir eklenmeli).
List<Map<String, dynamic>> countScanTargets(
    List<Map<String, dynamic>> lines, String code) {
  final product = [
    for (final l in lines)
      if (sameBarcode(l['barcode'], code)) l
  ];
  final lot = parseGs1(code)?.lot?.trim() ?? '';
  if (lot.isEmpty) return product;
  return [
    for (final l in product)
      if ('${l['lot_no'] ?? ''}'.trim() == lot) l
  ];
}

/// Okutmada satirin yeni sayilan miktari (+1).
double countScanIncrement(Map<String, dynamic> line) =>
    ((line['counted'] as num?)?.toDouble() ?? 0) + 1;
