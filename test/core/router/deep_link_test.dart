import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/router/app_router.dart';

void main() {
  group('splashLocationFor', () {
    test('hedef yolu ve sorgusunu from ile tasir', () {
      expect(splashLocationFor(Uri.parse('/home/m/orders?page=2')),
          '/splash?from=%2Fhome%2Fm%2Forders%3Fpage%3D2');
    });
    test('zaten splash ise parametre eklemez', () {
      expect(splashLocationFor(Uri.parse('/splash')), '/splash');
    });
  });

  group('afterSplashLocation', () {
    test('from varsa oraya doner', () {
      expect(afterSplashLocation(Uri.parse('/splash?from=%2Fhome%2Fm%2Forders%3Fpage%3D2')),
          '/home/m/orders?page=2');
    });
    test('from yoksa home', () {
      expect(afterSplashLocation(Uri.parse('/splash')), '/home');
    });
    test('auth/onboarding/splash hedefleri home\'a duser', () {
      for (final f in ['/login', '/register', '/otp', '/onboarding', '/splash']) {
        expect(afterSplashLocation(Uri.parse('/splash?from=${Uri.encodeComponent(f)}')), '/home', reason: f);
      }
    });
    test('harici veya gecersiz from home\'a duser', () {
      for (final f in ['https://evil.example/x', '//evil.example', 'home/m/orders', '/other']) {
        expect(afterSplashLocation(Uri.parse('/splash?from=${Uri.encodeComponent(f)}')), '/home', reason: f);
      }
    });
  });
}
