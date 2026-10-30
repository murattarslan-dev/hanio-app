// Davet koduyla giris formunun saf kurallari (test: invite_input_test.dart).

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Mailden kopyalanan kod "123 456" ya da "123-456" olabilir; yalniz rakamlar.
String normalizeInviteCode(String raw) => raw.replaceAll(RegExp(r'\D'), '');

/// E-posta kirpilir ve kucuk harfe cevrilir (API de ayni bicimde arar).
String normalizeInviteEmail(String raw) => raw.trim().toLowerCase();

/// Gonderilmeden once gosterilecek hata; gecerliyse null.
String? inviteInputError(String email, String code) {
  final e = normalizeInviteEmail(email);
  if (e.isEmpty) return 'Davet edilen e-posta adresini gir.';
  if (!_emailRe.hasMatch(e)) return 'Geçerli bir e-posta adresi gir.';
  final c = normalizeInviteCode(code);
  if (c.isEmpty) return 'E-postadaki davet kodunu gir.';
  if (c.length < 4) return 'Davet kodu eksik görünüyor.';
  return null;
}
