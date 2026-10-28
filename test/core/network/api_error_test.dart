import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/network/api_error.dart';

DioException _err(int status, Map<String, dynamic> body) {
  final req = RequestOptions(path: '/orders');
  return DioException(
      requestOptions: req,
      response: Response(requestOptions: req, statusCode: status, data: body));
}

void main() {
  test('teklif hakki bitince anlasilir mesaj', () {
    final e = _err(402, {
      'success': false,
      'error': {
        'code': 'no_credits',
        'message': 'teklif hakkiniz bitti; devam etmek icin hak paketi alin'
      },
    });
    expect(apiErrorMessage(e),
        'Teklif hakkınız bitti. Yeni teklif oluşturmak için hak paketi alın.');
  });

  test('diger hatalarda sunucu mesaji', () {
    final e = _err(400, {
      'success': false,
      'error': {'code': 'bad_request', 'message': 'gecersiz govde'},
    });
    expect(apiErrorMessage(e), 'gecersiz govde');
  });
}
