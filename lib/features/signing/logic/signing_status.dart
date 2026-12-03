/// Imza talebi (signature_requests) icin gorunum yardimcilari. Saf fonksiyonlar;
/// test/features/signing/signing_status_test.dart.
library;

import '../../../l10n/l10n.dart';

/// Talep hala imza bekliyor mu (link gonderildi / goruntulendi / islak imza bekleniyor).
bool signatureOpen(Map<String, dynamic>? r) {
  final s = r?['status'];
  return s == 'pending' || s == 'viewed';
}

bool signatureSigned(Map<String, dynamic>? r) => r?['status'] == 'signed';

/// Durum etiketi (firma tarafi).
String signatureStatusLabel(Map<String, dynamic> r) {
  final pdf = r['method'] == 'pdf';
  final l = l10nCurrent;
  return switch (r['status']) {
    'pending' => pdf ? l.signingStatusWetPending : l.signingStatusSent,
    'viewed' => l.signingStatusViewed,
    'signed' => pdf ? l.signingStatusWetSigned : l.signingStatusSigned,
    'declined' => l.signingStatusDeclined,
    'cancelled' => l.signingStatusCancelled,
    'expired' => l.signingStatusExpired,
    _ => l.signingStatusUnknown,
  };
}

/// Siparis detayinda imza karti cizilsin mi? Taslak teklifte her talep
/// (gonderim, bekleyen islak imza, red, yeniden gonderim); onayli, teslim
/// edilmis ya da iptal edilmis sipariste yalniz imzali talep: imzali belge
/// satis bittikten sonra da her zaman acilip paylasilabilmeli.
bool signatureCardVisible(
    Map<String, dynamic> order, Map<String, dynamic>? request) {
  if (request == null || (order['direction'] ?? '') == 'purchase') {
    return false;
  }
  return order['status'] == 'draft' || signatureSigned(request);
}

/// Imzali talepte erisilebilen belgeler.
enum SignedDocKind {
  /// Uzaktan imza: dondurulmus teklif + sozlesme, iki tarafin imzasi ve
  /// imza kaydi (PDF cihazda uretilir).
  signedOffer,

  /// Islak imza: yuklenen imzali belge (ozel `signed` klasoru).
  signedFile,

  /// Islak imza: imzaya gonderilen (dondurulmus) teklif + sozlesme.
  sentOffer,
}

/// Talebin acilabilir belgeleri (imzali degilse bos).
List<SignedDocKind> signedDocuments(Map<String, dynamic>? r) {
  if (!signatureSigned(r)) return const [];
  if (r!['method'] != 'pdf') return const [SignedDocKind.signedOffer];
  return [
    if ((r['file_url'] ?? '').toString().trim().isNotEmpty)
      SignedDocKind.signedFile,
    SignedDocKind.sentOffer,
  ];
}

/// Listeden (en yeni once) gosterilecek talep: once acik/imzali olan, yoksa en yenisi.
Map<String, dynamic>? currentSignatureRequest(List<Map<String, dynamic>> rows) {
  for (final r in rows) {
    if (signatureOpen(r) || signatureSigned(r)) return r;
  }
  return rows.isEmpty ? null : rows.first;
}

/// 2026-10-14T08:13:45Z -> 14.10.2026 11:13 (yerel saat). Gecersizse ''.
String trDateTime(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// ayse.kaya@klinik.com -> ay***@klinik.com
String maskEmail(String email) {
  final at = email.indexOf('@');
  if (at <= 0) return email;
  final head = email.substring(0, at);
  final keep = head.length <= 2 ? head.substring(0, 1) : head.substring(0, 2);
  return '$keep***${email.substring(at)}';
}

/// Imza kaydi sayfasinin satirlari (yalniz uzaktan imzali belgede).
List<MapEntry<String, String>> signatureAuditRows(Map<String, dynamic> r,
    {String contractName = ''}) {
  String s(Object? v) => (v ?? '').toString().trim();
  String who(String name, String title) =>
      title.isEmpty ? name : '$name ($title)';
  final l = l10nCurrent;
  final rows = <MapEntry<String, String>>[
    MapEntry(
        l.signingAuditDocument,
        contractName.isEmpty
            ? l.signingAuditDocOffer
            : l.signingAuditDocOfferWithContract(contractName)),
    MapEntry(l.signingAuditHash, s(r['document_hash'])),
    MapEntry(l.signingAuditSender,
        '${who(s(r['sender_name']), s(r['sender_title']))} · ${s(r['sender_email'])}'),
    MapEntry(l.signingAuditSentAt, trDateTime(r['sent_at'])),
    MapEntry(l.signingAuditRecipient, s(r['recipient_email'])),
    MapEntry(l.signingAuditViewedAt, trDateTime(r['viewed_at'])),
    MapEntry(
        l.signingAuditSigner, who(s(r['signer_name']), s(r['signer_title']))),
    MapEntry(l.signingAuditSignedAt, trDateTime(r['signed_at'])),
    MapEntry(l.signingAuditIp, s(r['signer_ip'])),
    MapEntry(l.signingAuditDevice, s(r['signer_user_agent'])),
    MapEntry(l.signingAuditConsents, l.signingAuditConsentsValue),
    MapEntry(l.signingAuditMethod, l.signingAuditMethodValue),
  ];
  return rows
      .where((e) => e.value.trim().isNotEmpty && e.value.trim() != '·')
      .toList();
}
