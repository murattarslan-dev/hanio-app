/// Form -> API govdesi ve dogrulama yardimcilari.
///
/// Duzenlemede bos birakilan alan GONDERILMELI: aksi halde API eski degeri
/// korur ve kullanici bir alani (telefon, not) silemez. Olusturmada bos alan
/// gonderilmez (API varsayilani kalir).
library;

import 'contact_links.dart' show emailPattern;
import 'format.dart' show parseNum;

/// [text]'i kirpip [body]'ye yazar. Bossa: olusturmada atlar; duzenlemede
/// [nullable] ise `null`, degilse `''` yazar (NOT NULL metin kolonlari).
void putText(Map<String, dynamic> body, String key, String text,
    {required bool editing, bool nullable = true}) {
  final t = text.trim();
  if (t.isNotEmpty) {
    body[key] = t;
  } else if (editing) {
    body[key] = nullable ? null : '';
  }
}

/// Secim/tarih gibi metin disi degerler: null ise duzenlemede `null` yazilir.
void putValue(Map<String, dynamic> body, String key, Object? value,
    {required bool editing}) {
  if (value == null || (value is String && value.trim().isEmpty)) {
    if (editing) body[key] = null;
    return;
  }
  body[key] = value;
}

// ------------------------------------------------------------- dogrulayicilar
// TextFormField.validator imzasi: gecerliyse null, degilse Turkce mesaj.

String? requiredText(String? v, {String message = 'Bu alan zorunlu'}) =>
    (v == null || v.trim().isEmpty) ? message : null;

String? emailText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return required ? 'E-posta zorunlu' : null;
  return emailPattern.hasMatch(t) ? null : 'Geçerli bir e-posta yaz';
}

/// Telefon: rakam, bosluk, +, (, ), - disinda karakter yok ve en az 10 rakam.
String? phoneText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return required ? 'Telefon zorunlu' : null;
  if (!RegExp(r'^[0-9+\s()\-]+$').hasMatch(t)) {
    return 'Geçerli bir telefon yaz';
  }
  final digits = t.replaceAll(RegExp(r'\D'), '');
  return digits.length < 10 ? 'Telefon en az 10 haneli olmalı' : null;
}

/// Vergi no (10 hane) ya da TCKN (11 hane).
String? taxNumberText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return required ? 'Vergi / TC no zorunlu' : null;
  if (!RegExp(r'^\d+$').hasMatch(t)) return 'Yalnız rakam yaz';
  return (t.length == 10 || t.length == 11)
      ? null
      : 'Vergi no 10, TC kimlik no 11 hanedir';
}

/// Yuzde (KDV, iskonto): 0-100 arasi. Bos gecilebilir (required degilse).
String? percentText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return required ? 'Oran zorunlu' : null;
  final n = parseNum(t);
  if (n == null) return 'Geçerli bir sayı yaz';
  if (n < 0 || n > 100) return '0 ile 100 arasında olmalı';
  return null;
}

/// Tutar/miktar: sayi olmali, [min] altinda olamaz (varsayilan 0).
String? amountText(String? v,
    {bool required = false, double min = 0, bool allowZero = true}) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return required ? 'Tutar zorunlu' : null;
  final n = parseNum(t);
  if (n == null) return 'Geçerli bir sayı yaz';
  if (n < min) return 'En az ${min == 0 ? '0' : min} olmalı';
  if (!allowZero && n == 0) return 'Sıfırdan büyük olmalı';
  return null;
}

/// Aralik filtresi: ikisi de doluysa min <= max.
String? rangeText(String? minText, String? maxText) {
  final a = parseNum(minText), b = parseNum(maxText);
  if (a != null && b != null && a > b) return 'En az, en çoktan büyük olamaz';
  return null;
}
