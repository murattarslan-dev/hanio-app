final _symbologyId = RegExp(r'^\][A-Za-z][0-9]');
final _nonAlnum = RegExp('[^0-9A-Za-z]');
final _gs1Gtin = RegExp(r'^01([0-9]{14})');
final _hriAi = RegExp(r'\(([0-9]{2,4})\)');
const _gs = '\u001d'; // FNC1 / GS ayraci

/// GS1 DataMatrix / GS1-128 kodundaki GTIN (AI 01), or.
/// `(01)08806169127099(11)250116(10)24C1559A` -> `08806169127099`.
/// GS1 degilse null.
String? gs1Gtin(String raw) {
  final s = raw.replaceFirst(_symbologyId, '').replaceAll(_nonAlnum, '');
  return _gs1Gtin.firstMatch(s)?.group(1);
}

/// Okutulan koddan urun barkodu: GS1 ise GTIN, degilse kodun kendisi.
String productBarcodeOf(String raw) => gs1Gtin(raw) ?? raw.trim();

/// Okutulan koddan yeni urunun takip turu: GS1 kodunda seri no (21) varsa
/// `serial`, yalniz parti no (10) varsa `lot`. Bilgi yoksa null (form varsayilani).
String? trackingOf(String raw) {
  final g = parseGs1(raw);
  if (g == null) return null;
  if (g.serial != null) return 'serial';
  if (g.lot != null) return 'lot';
  return null;
}

/// Barkod karsilastirma anahtari (API'deki NormalizeBarcode ile ayni kural):
/// sembol on eki (]d2) ve harf/rakam disi karakterler (bosluk, tire, GS)
/// atilir, buyuk harfe cevrilir, GS1 kodunda yalniz GTIN alinir (parti/SKT
/// eslesmeyi etkilemez), bastaki sifirlar atilir (UPC-A / EAN-13 / GTIN-14).
String normalizeBarcode(String s) => productBarcodeOf(s)
    .replaceAll(_nonAlnum, '')
    .toUpperCase()
    .replaceFirst(RegExp('^0+'), '');

/// Urunun barkodu okutulan kodla ayni mi (bos kod hicbir seyle eslesmez).
bool sameBarcode(Object? productBarcode, String code) {
  final c = normalizeBarcode(code);
  return c.isNotEmpty && normalizeBarcode('${productBarcode ?? ''}') == c;
}

/// GS1 kodunun ayristirilmis alanlari (implant/ilac kutularindaki DataMatrix).
class Gs1Data {
  const Gs1Data(
      {this.gtin, this.lot, this.serial, this.expiry, this.production});

  final String? gtin; // (01)
  final String? lot; // (10) parti
  final String? serial; // (21) seri
  final DateTime? expiry; // (17) son kullanma
  final DateTime? production; // (11) uretim
}

// Sabit uzunluklu AI'lar (deger uzunlugu). Digerleri GS'ye / sona kadar surer.
const _fixedAi = {
  '00': 18,
  '01': 14,
  '02': 14,
  '11': 6,
  '12': 6,
  '13': 6,
  '15': 6,
  '16': 6,
  '17': 6,
  '20': 2
};
// Desteklenen degisken uzunluklu AI'lar (en fazla uzunluk).
const _variableAi = {
  '10': 20,
  '21': 20,
  '22': 20,
  '30': 8,
  '37': 8,
  '240': 30,
  '241': 30,
  '250': 30
};

/// GS1 tarih alani (YYMMDD). GG=00 ayin son gunu demektir. Gecersizse null.
DateTime? _gs1Date(String v) {
  if (!RegExp(r'^[0-9]{6}$').hasMatch(v)) return null;
  final y = 2000 + int.parse(v.substring(0, 2));
  final m = int.parse(v.substring(2, 4));
  final d = int.parse(v.substring(4, 6));
  if (m < 1 || m > 12) return null;
  final last = DateTime(y, m + 1, 0).day;
  if (d > last) return null;
  return DateTime(y, m, d == 0 ? last : d);
}

/// Okutulan kodu GS1 eleman dizisi olarak ayristirir: ham (GS ayracli,
/// `]d2` on ekli olabilir) ya da insan okunur `(01)...(10)...` yazimi.
/// GS1 degilse (GTIN ile baslamiyorsa) null.
Gs1Data? parseGs1(String raw) {
  var s = raw.trim().replaceFirst(_symbologyId, '');
  final fields = <String, String>{};
  if (s.startsWith('(')) {
    // Insan okunur yazim: (AI)deger(AI)deger...
    final marks = _hriAi.allMatches(s).toList();
    for (var i = 0; i < marks.length; i++) {
      final end = i + 1 < marks.length ? marks[i + 1].start : s.length;
      fields[marks[i].group(1)!] = s.substring(marks[i].end, end).trim();
    }
  } else {
    // Ham yazim: sabit uzunluklu alanlar uzunlukla, digerleri GS ile biter.
    s = s.replaceFirst(RegExp('^$_gs+'), '');
    var i = 0;
    while (i < s.length) {
      if (s[i] == _gs) {
        i++;
        continue;
      }
      String? ai;
      for (final n in [2, 3]) {
        if (i + n > s.length) break;
        final c = s.substring(i, i + n);
        if (_fixedAi.containsKey(c) || _variableAi.containsKey(c)) {
          ai = c;
          break;
        }
      }
      if (ai == null) break; // taninmayan AI: kalanini birakiriz
      i += ai.length;
      final fixed = _fixedAi[ai];
      int end;
      if (fixed != null) {
        end = i + fixed;
        if (end > s.length) break;
      } else {
        final gs = s.indexOf(_gs, i);
        end = gs < 0 ? s.length : gs;
        if (end - i > _variableAi[ai]!) end = i + _variableAi[ai]!;
      }
      fields[ai] = s.substring(i, end);
      i = end;
    }
  }
  final gtin = fields['01'];
  if (gtin == null || !RegExp(r'^[0-9]{14}$').hasMatch(gtin)) return null;
  String? txt(String ai) {
    final v = fields[ai]?.replaceAll(_gs, '').trim();
    return v == null || v.isEmpty ? null : v;
  }

  return Gs1Data(
    gtin: gtin,
    lot: txt('10'),
    serial: txt('21'),
    expiry: fields['17'] == null ? null : _gs1Date(fields['17']!),
    production: fields['11'] == null ? null : _gs1Date(fields['11']!),
  );
}
