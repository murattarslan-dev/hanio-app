// KVKK aydinlatma metni ekraninin saf mantigi (bkz. hanio-api modules/privacy).

import '../../../l10n/l10n.dart';

/// API ile ayni ust sinir (karakter).
const kPrivacyNoticeMaxChars = 20000;

class PrivacyNoticeInfo {
  const PrivacyNoticeInfo({
    required this.custom,
    required this.text,
    required this.template,
    required this.missing,
    required this.publicUrl,
  });

  /// Ozel metin; null ise varsayilan sablon kullaniliyor.
  final String? custom;

  /// Sirket bilgileriyle doldurulmus, musteriye gosterilen metin.
  final String text;

  /// Varsayilan sablon (yer tutuculu).
  final String template;

  /// Metinde "(belirtilmemis)" cikacak sirket alanlari (address, email, phone).
  final List<String> missing;

  final String publicUrl;

  bool get isDefault => custom == null;

  factory PrivacyNoticeInfo.fromJson(Map<String, dynamic> j) {
    final c = j['custom'];
    return PrivacyNoticeInfo(
      custom: c is String && c.trim().isNotEmpty ? c : null,
      text: (j['text'] ?? '').toString(),
      template: (j['template'] ?? '').toString(),
      missing: [
        for (final m in (j['missing'] as List?) ?? const []) m.toString()
      ],
      publicUrl: (j['public_url'] ?? '').toString(),
    );
  }
}

/// Kaydedilecek ozel metin. Bos ya da sablonla birebir ayniysa null (varsayilan
/// kalsin: sablon guncellenince sirket de guncel metni alir).
String? customToSave(String edited, String template) {
  final t = edited.trim();
  if (t.isEmpty || t == template.trim()) return null;
  return t;
}

/// API alan adlarinin ekrandaki karsiliklari.
List<String> missingFieldLabels(List<String> fields) => [
      for (final f in fields)
        switch (f) {
          'address' => l10nCurrent.settingsFieldAddress,
          'email' => l10nCurrent.settingsFieldEmail,
          'phone' => l10nCurrent.settingsFieldPhone,
          _ => f,
        },
    ];
