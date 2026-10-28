import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/router/app_router.dart';

const _orders = '/home/m/orders?page=2';
final _enc = Uri.encodeComponent(_orders);

void main() {
  group('splashLocationFor', () {
    test('kabuk ici hedefi from ile tasir', () {
      expect(splashLocationFor(Uri.parse(_orders)), '/splash?from=$_enc');
    });
    test('kok / veya splash icin parametre eklemez', () {
      expect(splashLocationFor(Uri.parse('/splash')), '/splash');
      expect(splashLocationFor(Uri.parse('/')), '/splash');
      expect(splashLocationFor(Uri.parse('/login')), '/splash');
    });
  });

  group('loginLocationFor', () {
    test('splash uzerindeki from login\'e tasinir', () {
      expect(loginLocationFor(Uri.parse('/splash?from=$_enc')),
          '/login?from=$_enc');
    });
    test('kabuk icinden (or. oturum dusunce) konumun kendisi tasinir', () {
      expect(loginLocationFor(Uri.parse(_orders)), '/login?from=$_enc');
    });
    test('hedef yoksa duz login', () {
      expect(loginLocationFor(Uri.parse('/splash')), '/login');
    });
  });

  group('resumeLocation', () {
    test('splash, login, register ve otp uzerindeki from\'a doner', () {
      for (final p in ['/splash', '/login', '/register', '/otp']) {
        expect(resumeLocation(Uri.parse('$p?from=$_enc')), _orders, reason: p);
      }
    });
    test('from yoksa home', () {
      expect(resumeLocation(Uri.parse('/otp')), '/home');
    });
    test('auth/onboarding/splash hedefleri home\'a duser', () {
      for (final f in [
        '/login',
        '/register',
        '/otp',
        '/onboarding',
        '/splash'
      ]) {
        expect(
            resumeLocation(Uri.parse('/splash?from=${Uri.encodeComponent(f)}')),
            '/home',
            reason: f);
      }
    });
    test('harici veya gecersiz from home\'a duser', () {
      for (final f in [
        'https://evil.example/x',
        '//evil.example',
        'home/m/orders',
        '/other',
        '/homex'
      ]) {
        expect(
            resumeLocation(Uri.parse('/login?from=${Uri.encodeComponent(f)}')),
            '/home',
            reason: f);
      }
    });
  });
}
