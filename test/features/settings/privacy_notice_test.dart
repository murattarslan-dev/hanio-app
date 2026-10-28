import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/settings/logic/privacy_notice.dart';

void main() {
  test('API yanitini okur; bos ozel metin varsayilan sayilir', () {
    final i = PrivacyNoticeInfo.fromJson({
      'custom': null,
      'text': 'Doldurulmus',
      'template': 'Sablon {{UNVAN}}',
      'missing': ['address', 'phone'],
      'public_url': 'https://www.hanio.app/kvkk/abc',
    });
    expect(i.isDefault, isTrue);
    expect(i.missing, ['address', 'phone']);
    expect(PrivacyNoticeInfo.fromJson({'custom': '  '}).isDefault, isTrue);
    expect(PrivacyNoticeInfo.fromJson({'custom': 'Ozel'}).isDefault, isFalse);
  });

  test('sablonla ayni ya da bos metin varsayilan olarak kaydedilir', () {
    const tpl = 'Sablon {{UNVAN}}';
    expect(customToSave('  ', tpl), isNull);
    expect(customToSave(' Sablon {{UNVAN}} \n', tpl), isNull);
    expect(customToSave(' Ozel {{UNVAN}} ', tpl), 'Ozel {{UNVAN}}');
  });

  test('eksik alan etiketleri', () {
    expect(missingFieldLabels(['address', 'email', 'phone']),
        ['Adres', 'E-posta', 'Telefon']);
  });
}
