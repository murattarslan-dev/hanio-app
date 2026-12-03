import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/network/file_links.dart';
import 'package:hanio_app/features/signing/data/signed_documents.dart';
import 'package:hanio_app/features/signing/logic/signing_status.dart';
import 'package:image/image.dart' as img;

Map<String, dynamic> _req(
        {String method = 'link',
        String status = 'signed',
        String fileUrl = '',
        String? selected}) =>
    {
      'method': method,
      'status': status,
      if (fileUrl.isNotEmpty) 'file_url': fileUrl,
      if (fileUrl.isNotEmpty) 'file_name': 'imzali.jpg',
      if (selected != null) 'selected_option_id': selected,
      'document': {
        'order': {'code': 'ORD-7'},
        'contract': {'name': 'Satış sözleşmesi', 'body': 'Madde 1'},
        'options': [
          {
            'id': 'a',
            'label': 'Premium',
            'order': {'code': 'ORD-7', 'grand_total': 1200},
            'contract': {'name': 'Söz', 'body': 'toplam 1200 TRY'},
          },
          {
            'id': 'b',
            'label': 'Ekonomik',
            'order': {'code': 'ORD-7', 'grand_total': 900},
            'contract': {'name': 'Söz', 'body': 'toplam 900 TRY'},
          },
        ],
      },
    };

void main() {
  group('signatureCardVisible', () {
    test('taslakta her talep, sonrasinda yalniz imzali talep', () {
      final open = {'status': 'pending'};
      final signed = {'status': 'signed'};
      final cancelled = {'status': 'cancelled'};
      for (final st in ['confirmed', 'delivered', 'cancelled']) {
        final o = {'status': st, 'direction': 'sale'};
        expect(signatureCardVisible(o, signed), isTrue, reason: st);
        expect(signatureCardVisible(o, cancelled), isFalse, reason: st);
      }
      final draft = {'status': 'draft', 'direction': 'sale'};
      expect(signatureCardVisible(draft, open), isTrue);
      expect(signatureCardVisible(draft, cancelled), isTrue);
      expect(signatureCardVisible(draft, null), isFalse);
      expect(
          signatureCardVisible(
              {'status': 'delivered', 'direction': 'purchase'}, signed),
          isFalse);
    });
  });

  group('signedDocuments', () {
    test('uzaktan imza: imzali teklif + sozlesme', () {
      expect(signedDocuments(_req()), [SignedDocKind.signedOffer]);
    });
    test('islak imza: yuklenen belge + gonderilen teklif', () {
      expect(signedDocuments(_req(method: 'pdf', fileUrl: 'https://x/y.pdf')),
          [SignedDocKind.signedFile, SignedDocKind.sentOffer]);
      expect(signedDocuments(_req(method: 'pdf')), [SignedDocKind.sentOffer]);
    });
    test('imzasiz talepte belge yok', () {
      expect(signedDocuments(_req(status: 'viewed')), isEmpty);
      expect(signedDocuments(null), isEmpty);
    });
  });

  group('signedPdfs', () {
    test('imzalanan opsiyon ve dosya adlari', () {
      final docs = signedPdfs(_req(selected: 'b'));
      expect(docs, hasLength(1));
      expect(docs.single.title, 'İmzalı Teklif ve Sözleşme');
      expect(docs.single.phrase, 'imzalı teklif ve sözleşme');
      expect(docs.single.subtitle, 'Seçilen opsiyon: Ekonomik');
      expect(docs.single.fileName, 'imzali-teklif-ORD-7.pdf');
    });

    test('islak imza: yuklenen dosya indirilir, foto PDFe sarilir', () async {
      final png =
          Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4)));
      final urls = <String>[];
      final docs = signedPdfs(
          _req(method: 'pdf', fileUrl: 'https://api.test/api/v1/files/k.jpg'),
          download: (u) async {
        urls.add(u);
        return png;
      });
      expect(docs.map((d) => d.fileName),
          ['imzali-belge-ORD-7.pdf', 'teklif-ORD-7.pdf']);
      final file = docs.first;
      expect(file.sourceUrl, 'https://api.test/api/v1/files/k.jpg');
      expect(file.subtitle, 'imzali.jpg');
      final pdf = await file.bytes();
      expect(isPdfBytes(pdf), isTrue);
      await file.bytes();
      expect(urls, hasLength(1), reason: 'icerik bir kez indirilir');
    });

    test('indirme hatasi saklanmaz, sonraki istek yeniden dener', () async {
      var calls = 0;
      final file = signedPdfs(_req(method: 'pdf', fileUrl: 'https://x/y.pdf'),
          download: (_) async {
        calls++;
        if (calls == 1) throw Exception('ag');
        return Uint8List.fromList('%PDF-1.4'.codeUnits);
      }).first;
      await expectLater(file.bytes(), throwsException);
      expect(isPdfBytes(await file.bytes()), isTrue);
      expect(calls, 2);
    });
  });

  test('PDF dosyasi oldugu gibi kalir', () async {
    final pdf = Uint8List.fromList('%PDF-1.7 ...'.codeUnits);
    expect(identical(await signedFilePdf(pdf), pdf), isTrue);
    expect(isPdfBytes(Uint8List.fromList([1, 2])), isFalse);
  });

  group('FileLinks.bytes', () {
    test('ozel dosya gecici linkle, oturum basligi olmadan indirilir',
        () async {
      final api = _Adapter();
      final dio = Dio()..httpClientAdapter = api;
      final download = Dio()..httpClientAdapter = api;
      final links = FileLinks(dio: dio, download: download);
      const url = 'https://api.test/api/v1/files/co/signed/a.pdf';
      final b = await links.bytes(url);
      expect(String.fromCharCodes(b), '%PDF-1');
      // Link reddedilince (suresi doldu) yenilenip bir kez daha denenir.
      api.rejectNext = true;
      await links.bytes(url);
      expect(api.linkCalls, 2);
    });

    test('http(s) disi adres reddedilir', () {
      expect(() => FileLinks(dio: Dio()).bytes('javascript:alert(1)'),
          throwsArgumentError);
    });
  });
}

class _Adapter implements HttpClientAdapter {
  int linkCalls = 0;
  bool rejectNext = false;

  @override
  Future<ResponseBody> fetch(
      RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    if (o.path.endsWith('/files/link')) {
      linkCalls++;
      return ResponseBody.fromString(
          '{"data":{"url":"https://api.test/api/v1/files/co/signed/a.pdf?t=$linkCalls","expires_in":600}}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType]
          });
    }
    if (rejectNext) {
      rejectNext = false;
      return ResponseBody.fromString('{}', 401);
    }
    return ResponseBody.fromBytes('%PDF-1'.codeUnits, 200);
  }

  @override
  void close({bool force = false}) {}
}
