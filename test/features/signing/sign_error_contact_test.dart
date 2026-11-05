import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/signing/logic/sign_error_contact.dart';

void main() {
  test('details yoksa null', () {
    expect(SignErrorContact.fromErrorBody(null), isNull);
    expect(
        SignErrorContact.fromErrorBody({
          'error': {'code': 'link_expired'}
        }),
        isNull);
    expect(
        SignErrorContact.fromErrorBody({
          'error': {'code': 'link_expired', 'details': {}}
        }),
        isNull);
  });

  test('gonderen ve sirket bilgisi okunur', () {
    final c = SignErrorContact.fromErrorBody({
      'error': {
        'code': 'link_cancelled',
        'details': {
          'company_name': 'Yildiz Medikal',
          'company_phone': '0212 000 00 00',
          'company_email': 'info@yildiz.example',
          'sender_name': 'Ayşe Kaya',
          'sender_title': 'Satış',
          'sender_email': 'ayse@yildiz.example',
        }
      }
    })!;
    expect(c.companyName, 'Yildiz Medikal');
    expect(c.senderLine, 'Ayşe Kaya · Satış');
    expect(c.email, 'ayse@yildiz.example');
    expect(c.dialNumber, '02120000000');
  });

  test('gonderen e-postasi yoksa sirket e-postasi; gecersiz e-posta atilir',
      () {
    final c = SignErrorContact.fromErrorBody({
      'error': {
        'details': {
          'company_name': 'X',
          'company_email': 'info@x.example',
          'sender_email': 'gecersiz',
        }
      }
    })!;
    expect(c.senderEmail, '');
    expect(c.email, 'info@x.example');
    expect(c.senderLine, '');
  });
}
