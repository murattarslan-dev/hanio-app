import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/config/env.dart';
import 'package:hanio_app/features/documents/presentation/pdf_renderer.dart'
    show privacyNoticeLine;
import 'package:hanio_app/features/signing/signing_module.dart';

void main() {
  test('aydinlatma metni sayfasi oturumsuz acilir', () {
    expect(SigningRoutes.isPublic(SigningRoutes.notice('abc')), isTrue);
    expect(SigningRoutes.isPublic(SigningRoutes.sign('tok')), isTrue);
    expect(SigningRoutes.isPublic('/home/settings'), isFalse);
  });

  test('PDF altinda sirketin metin baglantisi', () {
    expect(Env.privacyNoticeUrl('abc'), 'https://www.hanio.app/kvkk/abc');
    expect(privacyNoticeLine({'id': 'abc'}),
        contains('https://www.hanio.app/kvkk/abc'));
    expect(privacyNoticeLine({'name': 'Acme'}), isNull);
  });
}
