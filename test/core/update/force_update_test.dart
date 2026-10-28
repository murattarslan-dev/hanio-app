import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/network/api_error.dart';
import 'package:hanio_app/core/update/force_update.dart';

DioException _err(int status, Object? body) {
  final req = RequestOptions(path: '/auth/me');
  return DioException(
      requestOptions: req,
      response: Response(requestOptions: req, statusCode: status, data: body));
}

void main() {
  test('426 upgrade_required minimum surumu verir', () {
    final e = _err(426, {
      'success': false,
      'error': {
        'code': 'upgrade_required',
        'message': 'x',
        'min_version': '0.1.8'
      },
    });
    expect(upgradeRequiredMinVersion(e), '0.1.8');
    expect(apiErrorMessage(e),
        'Uygulamanın yeni bir sürümü var. Devam etmek için güncelleyin.');
  });

  test('govdesiz 426 da guncelleme sayilir', () {
    expect(upgradeRequiredMinVersion(_err(426, null)), '');
  });

  test('baska durum ya da kod guncelleme degildir', () {
    expect(
        upgradeRequiredMinVersion(_err(401, {
          'error': {'code': 'unauthorized'}
        })),
        isNull);
    expect(
        upgradeRequiredMinVersion(_err(426, {
          'error': {'code': 'baska'}
        })),
        isNull);
  });

  test('trigger bir kez acilir', () {
    ForceUpdate.trigger('0.1.8');
    ForceUpdate.trigger('0.2.0');
    expect(ForceUpdate.required.value, '0.1.8');
    ForceUpdate.required.value = null;
  });
}
