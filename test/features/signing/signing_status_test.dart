import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/signing/logic/signing_status.dart';

void main() {
  test('durum etiketleri yonteme gore', () {
    expect(signatureStatusLabel({'status': 'pending', 'method': 'link'}),
        'Müşteriye gönderildi');
    expect(signatureStatusLabel({'status': 'pending', 'method': 'pdf'}),
        'Islak imza bekleniyor');
    expect(signatureStatusLabel({'status': 'signed', 'method': 'pdf'}),
        'İmzalı belge yüklendi');
    expect(signatureStatusLabel({'status': 'signed', 'method': 'link'}),
        'İmzalandı');
    expect(signatureStatusLabel({'status': 'declined', 'method': 'link'}),
        'Reddedildi');
  });

  test('gosterilecek talep: acik ya da imzali olan onde', () {
    final rows = [
      {'id': '3', 'status': 'cancelled'},
      {'id': '2', 'status': 'viewed'},
      {'id': '1', 'status': 'declined'},
    ];
    expect(currentSignatureRequest(rows)?['id'], '2');
    expect(
        currentSignatureRequest([
          {'id': '9', 'status': 'declined'},
          {'id': '8', 'status': 'cancelled'},
        ])?['id'],
        '9');
    expect(currentSignatureRequest(const []), isNull);
  });

  test('e-posta maskeleme', () {
    expect(maskEmail('ayse.kaya@klinik.com'), 'ay***@klinik.com');
    expect(maskEmail('a@b.com'), 'a***@b.com');
    expect(maskEmail('gecersiz'), 'gecersiz');
  });

  test('imza kaydi satirlari bos alanlari atlar', () {
    final rows = signatureAuditRows({
      'document_hash': 'abc',
      'sender_name': 'Ali',
      'sender_email': 'ali@x.com',
      'signer_name': 'Ayşe',
      'signer_title': 'Müdür',
      'signer_ip': '203.0.113.7',
    }, contractName: 'Satış Sözleşmesi');
    final m = {for (final e in rows) e.key: e.value};
    expect(m['Belge'], 'Teklif + Satış Sözleşmesi');
    expect(m['İmzalayan'], 'Ayşe (Müdür)');
    expect(m['Gönderen (firma adına)'], 'Ali · ali@x.com');
    expect(m.containsKey('İmza zamanı'), isFalse);
    expect(m.containsKey('Cihaz / tarayıcı'), isFalse);
  });
}
