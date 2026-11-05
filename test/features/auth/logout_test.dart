import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/network/dio_client.dart';
import 'package:hanio_app/core/push/push_service.dart';
import 'package:hanio_app/core/storage/token_storage.dart';
import 'package:hanio_app/features/auth/data/auth_repository.dart';
import 'package:hanio_app/features/auth/logic/auth_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('logoutBody', () {
    test('bu cihaz: scope=current + fid', () {
      expect(logoutBody(allDevices: false, fid: 'fid-1'),
          {'scope': 'current', 'fid': 'fid-1'});
    });

    test('bu cihaz, push kaydi yok: fid gonderilmez', () {
      expect(logoutBody(allDevices: false), {'scope': 'current'});
      expect(logoutBody(allDevices: false, fid: '  '), {'scope': 'current'});
    });

    test('tum cihazlar: scope=all, fid yok', () {
      expect(logoutBody(allDevices: true, fid: 'fid-1'), {'scope': 'all'});
    });
  });

  test('PushService.currentFid: kayit yokken null', () {
    final push = PushService(DioClient(TokenStorage(secureEnabled: false)));
    expect(push.currentFid, isNull);
  });

  group('AuthCubit.logout', () {
    late List<RequestOptions> sent;
    late AuthRepository repo;
    late TokenStorage storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = TokenStorage(secureEnabled: false);
      await storage.save(access: 'a', refresh: '');
      final client = DioClient(storage);
      sent = [];
      client.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add(o);
        h.resolve(Response(requestOptions: o, statusCode: 200, data: {
          'data': {'message': 'ok'}
        }));
      }));
      repo = AuthRepository(client, storage);
    });

    test('varsayilan: yalniz bu cihaz, yerel oturum silinir', () async {
      final cubit = AuthCubit(repo);
      await cubit.logout();
      expect(sent.single.path, '/auth/logout');
      expect(sent.single.data, {'scope': 'current'});
      expect(cubit.state.status, AuthStatus.unauthenticated);
      expect(await storage.accessToken, isNull);
    });

    test('allDevices: scope=all', () async {
      final cubit = AuthCubit(repo);
      await cubit.logout(allDevices: true);
      expect(sent.single.data, {'scope': 'all'});
      expect(cubit.state.status, AuthStatus.unauthenticated);
    });

    test('istek basarisiz olsa da cikis tamamlanir', () async {
      final client = DioClient(storage);
      client.dio.interceptors.add(InterceptorsWrapper(
          onRequest: (o, h) => h.reject(DioException(
              requestOptions: o, type: DioExceptionType.connectionError))));
      final cubit = AuthCubit(AuthRepository(client, storage));
      await cubit.logout();
      expect(cubit.state.status, AuthStatus.unauthenticated);
      expect(await storage.accessToken, isNull);
    });
  });

  group('AuthCubit.check', () {
    late TokenStorage storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = TokenStorage(secureEnabled: false);
      await storage.save(access: 'a', refresh: 'r');
    });

    AuthRepository repoWith(
        void Function(RequestOptions, RequestInterceptorHandler) on) {
      final client = DioClient(storage);
      client.dio.interceptors.add(InterceptorsWrapper(onRequest: on));
      return AuthRepository(client, storage);
    }

    test('ag hatasi: girise atilmaz, hata + tekrar dene', () async {
      var fail = true;
      final cubit = AuthCubit(repoWith((o, h) {
        if (fail) {
          h.reject(DioException(
              requestOptions: o, type: DioExceptionType.connectionError));
        } else {
          h.resolve(Response(requestOptions: o, statusCode: 200, data: {
            'data': {
              'user': {'id': 'u1', 'email': 'a@b.example', 'name': 'A'}
            }
          }));
        }
      }));
      await cubit.check();
      expect(cubit.state.status, AuthStatus.unknown);
      expect(cubit.state.error, isNotNull);

      fail = false;
      await cubit.check();
      expect(cubit.state.status, AuthStatus.authenticated);
      expect(cubit.state.error, isNull);
    });

    test('yetki hatasi (403): oturum yok', () async {
      final cubit = AuthCubit(repoWith((o, h) => h.reject(DioException(
          requestOptions: o,
          response: Response(requestOptions: o, statusCode: 403)))));
      await cubit.check();
      expect(cubit.state.status, AuthStatus.unauthenticated);
    });
  });
}
