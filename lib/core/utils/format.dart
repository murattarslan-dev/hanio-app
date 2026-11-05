import 'package:flutter/services.dart';

/// Turkce sayi bicimlendirme: binlik ayirici "." ve ondalik ayirici ",".
/// money(10000) -> "10.000,00", qty(10000) -> "10.000".

double? parseNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  var s = v.toString().trim();
  if (s.isEmpty) return null;
  s = s.replaceAll(' ', '');
  // Turkce girdi (10.000,50) -> 10000.50
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  return double.tryParse(s);
}

/// Form girdisinden (10.000,50) saf sayi stringi (10000.50) uretir.
String unformatInput(String text) =>
    text.replaceAll('.', '').replaceAll(',', '.').trim();

String _group(String intDigits) {
  final n = intDigits.length;
  if (n <= 3) return intDigits;
  final buf = StringBuffer();
  for (var i = 0; i < n; i++) {
    if (i != 0 && (n - i) % 3 == 0) buf.write('.');
    buf.write(intDigits[i]);
  }
  return buf.toString();
}

/// Para: her zaman 2 ondalik. Opsiyonel para birimi ekler.
String money(dynamic v, {String? currency}) {
  final d = parseNum(v) ?? 0;
  final neg = d < 0;
  final fixed = d.abs().toStringAsFixed(2);
  final dot = fixed.indexOf('.');
  var out = '${_group(fixed.substring(0, dot))},${fixed.substring(dot + 1)}';
  if (neg) out = '-$out';
  if (currency != null && currency.isNotEmpty) out = '$out $currency';
  return out;
}

/// Miktar: 4 ondalige kadar, sondaki sifirlar atilir. (30 -> "30", 10000.5 -> "10.000,5")
String qty(dynamic v) {
  final d = parseNum(v) ?? 0;
  final neg = d < 0;
  var s = d.abs().toStringAsFixed(4);
  s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  String intPart;
  String? dec;
  final i = s.indexOf('.');
  if (i >= 0) {
    intPart = s.substring(0, i);
    dec = s.substring(i + 1);
  } else {
    intPart = s;
  }
  var out = _group(intPart);
  if (dec != null && dec.isNotEmpty) out = '$out,$dec';
  if (neg) out = '-$out';
  return out;
}

/// Form alani baslangic degeri icin (duzenleme): 10000 -> "10.000".
String numToInput(dynamic v) {
  final d = parseNum(v);
  if (d == null) return '';
  return qty(d);
}

/// Sayi girisi icin: yazildikca binlik ayirici ekler, ondalik icin virgul.
class ThousandsInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldV, TextEditingValue newV) {
    var t = newV.text;
    if (t.isEmpty) return newV;
    t = t.replaceAll('.', '');
    final firstComma = t.indexOf(',');
    String intRaw;
    String? decRaw;
    if (firstComma >= 0) {
      intRaw = t.substring(0, firstComma).replaceAll(RegExp(r'[^0-9]'), '');
      decRaw = t.substring(firstComma + 1).replaceAll(RegExp(r'[^0-9]'), '');
    } else {
      intRaw = t.replaceAll(RegExp(r'[^0-9]'), '');
    }
    if (intRaw.isEmpty && decRaw != null) intRaw = '0';
    var out = _group(intRaw);
    if (decRaw != null) out = '$out,$decRaw';
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

/// Turkce buyuk harf: "imzalandı" -> "İMZALANDI" (Dart'in toUpperCase'i
/// noktali i'yi I yapar).
String trUpper(String s) =>
    s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Tek tarih bicimi: "28.10.2026". DateTime ya da API metni ("2026-10-28",
/// "2026-10-28T00:00:00Z"); okunamazsa ''.
String dayText(dynamic v) {
  final d = v is DateTime ? v : DateTime.tryParse('${v ?? ''}');
  if (d == null) return '';
  // Gece yarisi UTC ("2026-10-28T00:00:00Z") takvim gunudur, kaydirilmaz;
  // saatli zaman damgasi (created_at) yerel gune cevrilir.
  final dateOnly = v is DateTime ||
      '$v'.length <= 10 ||
      (d.isUtc && d.hour == 0 && d.minute == 0 && d.second == 0);
  final l = dateOnly ? d : d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}.${l.month.toString().padLeft(2, '0')}.${l.year}';
}

/// Tarih + saat, yerel saatle: "28.10.2026 14:05". API zaman damgalari UTC
/// gelir; ISO metni kesip gostermek (split('T')) saati 3 saat kaydirir.
String dateTimeText(dynamic v) {
  final d = v is DateTime ? v : DateTime.tryParse('${v ?? ''}');
  if (d == null) return '';
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.day)}.${two(l.month)}.${l.year} ${two(l.hour)}:${two(l.minute)}';
}

/// Yalniz saat, yerel: "14:05".
String timeText(dynamic v) {
  final d = v is DateTime ? v : DateTime.tryParse('${v ?? ''}');
  if (d == null) return '';
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}
