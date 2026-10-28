/// Imza talebi (signature_requests) icin gorunum yardimcilari. Saf fonksiyonlar;
/// test/features/signing/signing_status_test.dart.
library;

/// Talep hala imza bekliyor mu (link gonderildi / goruntulendi / islak imza bekleniyor).
bool signatureOpen(Map<String, dynamic>? r) {
  final s = r?['status'];
  return s == 'pending' || s == 'viewed';
}

bool signatureSigned(Map<String, dynamic>? r) => r?['status'] == 'signed';

/// Durum etiketi (firma tarafi).
String signatureStatusLabel(Map<String, dynamic> r) {
  final pdf = r['method'] == 'pdf';
  return switch (r['status']) {
    'pending' => pdf ? 'Islak imza bekleniyor' : 'Müşteriye gönderildi',
    'viewed' => 'Müşteri belgeyi açtı',
    'signed' => pdf ? 'İmzalı belge yüklendi' : 'İmzalandı',
    'declined' => 'Reddedildi',
    'cancelled' => 'İptal edildi',
    'expired' => 'Süresi doldu',
    _ => 'Bilinmiyor',
  };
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
  final rows = <MapEntry<String, String>>[
    MapEntry(
        'Belge', contractName.isEmpty ? 'Teklif' : 'Teklif + $contractName'),
    MapEntry('Belge parmak izi (SHA-256)', s(r['document_hash'])),
    MapEntry('Gönderen (firma adına)',
        '${who(s(r['sender_name']), s(r['sender_title']))} · ${s(r['sender_email'])}'),
    MapEntry('Gönderim zamanı', trDateTime(r['sent_at'])),
    MapEntry('Alıcı e-posta', s(r['recipient_email'])),
    MapEntry('İlk görüntülenme', trDateTime(r['viewed_at'])),
    MapEntry('İmzalayan', who(s(r['signer_name']), s(r['signer_title']))),
    MapEntry('İmza zamanı', trDateTime(r['signed_at'])),
    MapEntry('IP adresi', s(r['signer_ip'])),
    MapEntry('Cihaz / tarayıcı', s(r['signer_user_agent'])),
    const MapEntry('Onaylar',
        'Teklifi ve sözleşmeyi okuduğunu ve kabul ettiğini; KVKK aydınlatma metnini okuduğunu onayladı.'),
    const MapEntry('Yöntem',
        'Basit elektronik imza (e-posta ile iletilen kişiye özel bağlantı) · hanio.app'),
  ];
  return rows
      .where((e) => e.value.trim().isNotEmpty && e.value.trim() != '·')
      .toList();
}
