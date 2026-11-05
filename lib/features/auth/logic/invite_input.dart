// Davet koduyla giris formunun saf kurallari (test: invite_input_test.dart).

import '../../../l10n/l10n.dart';

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Mailden kopyalanan kod "123 456" ya da "123-456" olabilir; yalniz rakamlar.
String normalizeInviteCode(String raw) => raw.replaceAll(RegExp(r'\D'), '');

/// E-posta kirpilir ve kucuk harfe cevrilir (API de ayni bicimde arar).
String normalizeInviteEmail(String raw) => raw.trim().toLowerCase();

/// Gonderilmeden once gosterilecek hata; gecerliyse null.
String? inviteInputError(String email, String code) {
  final e = normalizeInviteEmail(email);
  if (e.isEmpty) return l10nCurrent.authInviteEmailRequired;
  if (!_emailRe.hasMatch(e)) return l10nCurrent.authInviteEmailInvalid;
  final c = normalizeInviteCode(code);
  if (c.isEmpty) return l10nCurrent.authInviteCodeRequired;
  if (c.length < 4) return l10nCurrent.authInviteCodeShort;
  return null;
}
