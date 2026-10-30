import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/router/app_router.dart';
import 'package:hanio_app/features/auth/auth_module.dart';
import 'package:hanio_app/features/auth/logic/invite_input.dart';

void main() {
  test('kod yalniz rakamlara indirgenir', () {
    expect(normalizeInviteCode(' 123 456 '), '123456');
    expect(normalizeInviteCode('123-456'), '123456');
    expect(normalizeInviteCode('abc'), '');
  });

  test('e-posta kirpilir ve kucuk harfe cevrilir', () {
    expect(normalizeInviteEmail('  Ali@Firma.COM '), 'ali@firma.com');
  });

  test('gecerli girdi hatasizdir', () {
    expect(inviteInputError('ali@firma.com', '123 456'), isNull);
  });

  test('eksik ya da bozuk girdi hata verir', () {
    expect(inviteInputError('', '123456'), isNotNull);
    expect(inviteInputError('ali@firma', '123456'), isNotNull);
    expect(inviteInputError('ali@firma.com', ''), isNotNull);
    expect(inviteInputError('ali@firma.com', '12'), isNotNull);
  });

  test('davet sayfasi oturumsuz acilir, hedef (from) korunur', () {
    expect(AuthRoutes.guestPages, contains(AuthRoutes.invite));
    final u =
        Uri.parse('/invite?email=ali%40firma.com&from=%2Fhome%2Fm%2Forders');
    expect(resumeLocation(u), '/home/m/orders');
    expect(loginLocationFor(u), '/login?from=%2Fhome%2Fm%2Forders');
  });
}
