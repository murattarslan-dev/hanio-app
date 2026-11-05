import '../../../core/utils/contact_links.dart';

/// Iptal edilmis / suresi dolmus imza linkinde (410 link_cancelled,
/// link_expired) API'nin `error.details`'te verdigi gonderen bilgisi.
/// Musteri yeni link icin firmaya buradan ulasir.
class SignErrorContact {
  const SignErrorContact({
    this.companyName = '',
    this.companyPhone = '',
    this.companyEmail = '',
    this.senderName = '',
    this.senderTitle = '',
    this.senderEmail = '',
  });

  final String companyName;
  final String companyPhone;
  final String companyEmail;
  final String senderName;
  final String senderTitle;
  final String senderEmail;

  /// Hata govdesinden (`{error: {code, details}}`) okur. Bilgi yoksa null.
  static SignErrorContact? fromErrorBody(Object? body) {
    final err = body is Map ? body['error'] : null;
    final d = err is Map ? err['details'] : null;
    if (d is! Map) return null;
    String s(String k) => (d[k] ?? '').toString().trim();
    String mail(String k) => emailPattern.hasMatch(s(k)) ? s(k) : '';
    final c = SignErrorContact(
      companyName: s('company_name'),
      companyPhone: s('company_phone'),
      companyEmail: mail('company_email'),
      senderName: s('sender_name'),
      senderTitle: s('sender_title'),
      senderEmail: mail('sender_email'),
    );
    return c.isEmpty ? null : c;
  }

  bool get isEmpty =>
      companyName.isEmpty &&
      companyPhone.isEmpty &&
      companyEmail.isEmpty &&
      senderName.isEmpty &&
      senderEmail.isEmpty;

  /// Yazilacak adres: once gonderen temsilci, yoksa sirket.
  String get email => senderEmail.isNotEmpty ? senderEmail : companyEmail;

  /// Gonderen satiri: "Ayse Kaya · Satis Muduru".
  String get senderLine =>
      [senderName, senderTitle].where((e) => e.isNotEmpty).join(' · ');

  /// tel: icin numara (rakam ve +); bossa ''.
  String get dialNumber => companyPhone.replaceAll(RegExp(r'[^0-9+]'), '');
}
