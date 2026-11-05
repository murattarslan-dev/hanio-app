// Profil / sirket formu alan kurallari (saf, testli).

import '../../../l10n/l10n.dart';

/// Cinsiyet secenekleri: API degeri -> ekranda gorunen etiket (etkin dil).
/// Degerler API'ye oldugu gibi gider (degistirme).
Map<String, String> get kGenderLabels => {
      'erkek': l10nCurrent.settingsGenderMale,
      'kadin': l10nCurrent.settingsGenderFemale,
      'diger': l10nCurrent.settingsGenderOther,
    };

/// TC kimlik no: 11 hane, 0 ile baslamaz ve iki kontrol hanesi tutar.
/// Bos gecilebilir (zorunlu degil).
String? nationalIdText(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  if (!RegExp(r'^\d{11}$').hasMatch(t)) {
    return l10nCurrent.settingsNationalIdLength;
  }
  if (!isValidTcKimlik(t)) return l10nCurrent.settingsNationalIdInvalid;
  return null;
}

/// TC kimlik no algoritmasi: d10 = ((d1+d3+d5+d7+d9)*7 - (d2+d4+d6+d8)) mod 10,
/// d11 = (d1..d10 toplami) mod 10.
bool isValidTcKimlik(String t) {
  if (!RegExp(r'^[1-9]\d{10}$').hasMatch(t)) return false;
  final d = [for (final c in t.split('')) int.parse(c)];
  final odd = d[0] + d[2] + d[4] + d[6] + d[8];
  final even = d[1] + d[3] + d[5] + d[7];
  final d10 = ((odd * 7 - even) % 10 + 10) % 10;
  if (d[9] != d10) return false;
  final sum10 = d.take(10).fold<int>(0, (a, b) => a + b);
  return d[10] == sum10 % 10;
}

/// Posta kodu: bos ya da 5 hane.
String? postalCodeText(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  return RegExp(r'^\d{5}$').hasMatch(t)
      ? null
      : l10nCurrent.settingsPostalCodeLength;
}

/// Tarih alaninin API degeri (YYYY-MM-DD). Saat kismi atilir.
String? dateOnlyValue(dynamic v) {
  final s = '${v ?? ''}'.trim();
  if (s.length < 10) return null;
  final d = DateTime.tryParse(s.substring(0, 10));
  if (d == null) return null;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}
