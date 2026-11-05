/// Form -> API govdesi ve dogrulama yardimcilari.
///
/// Duzenlemede bos birakilan alan GONDERILMELI: aksi halde API eski degeri
/// korur ve kullanici bir alani (telefon, not) silemez. Olusturmada bos alan
/// gonderilmez (API varsayilani kalir).
library;

import '../../l10n/l10n.dart';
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
// TextFormField.validator imzasi: gecerliyse null, degilse mesaj (etkin dilde,
// `l10nCurrent`).

String? requiredText(String? v, {String? message}) =>
    (v == null || v.trim().isEmpty)
        ? (message ?? l10nCurrent.coreValidationRequired)
        : null;

String? emailText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  final l = l10nCurrent;
  if (t.isEmpty) return required ? l.coreValidationEmailRequired : null;
  return emailPattern.hasMatch(t) ? null : l.coreValidationEmailInvalid;
}

/// Telefon: rakam, bosluk, +, (, ), - disinda karakter yok ve en az 10 rakam.
String? phoneText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  final l = l10nCurrent;
  if (t.isEmpty) return required ? l.coreValidationPhoneRequired : null;
  if (!RegExp(r'^[0-9+\s()\-]+$').hasMatch(t)) {
    return l.coreValidationPhoneInvalid;
  }
  final digits = t.replaceAll(RegExp(r'\D'), '');
  return digits.length < 10 ? l.coreValidationPhoneShort : null;
}

/// Vergi no (10 hane) ya da TCKN (11 hane).
String? taxNumberText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  final l = l10nCurrent;
  if (t.isEmpty) return required ? l.coreValidationTaxRequired : null;
  if (!RegExp(r'^\d+$').hasMatch(t)) return l.coreValidationDigitsOnly;
  return (t.length == 10 || t.length == 11) ? null : l.coreValidationTaxLength;
}

/// Yuzde (KDV, iskonto): 0-100 arasi. Bos gecilebilir (required degilse).
String? percentText(String? v, {bool required = false}) {
  final t = (v ?? '').trim();
  final l = l10nCurrent;
  if (t.isEmpty) return required ? l.coreValidationRateRequired : null;
  final n = parseNum(t);
  if (n == null) return l.coreValidationNumberInvalid;
  if (n < 0 || n > 100) return l.coreValidationPercentRange;
  return null;
}

/// Tutar/miktar: sayi olmali, [min] altinda olamaz (varsayilan 0).
String? amountText(String? v,
    {bool required = false, double min = 0, bool allowZero = true}) {
  final t = (v ?? '').trim();
  final l = l10nCurrent;
  if (t.isEmpty) return required ? l.coreValidationAmountRequired : null;
  final n = parseNum(t);
  if (n == null) return l.coreValidationNumberInvalid;
  if (n < min) return l.coreValidationMin(min == 0 ? '0' : '$min');
  if (!allowZero && n == 0) return l.coreValidationPositive;
  return null;
}

/// Aralik filtresi: ikisi de doluysa min <= max.
String? rangeText(String? minText, String? maxText) {
  final a = parseNum(minText), b = parseNum(maxText);
  if (a != null && b != null && a > b) {
    return l10nCurrent.coreValidationRangeOrder;
  }
  return null;
}
