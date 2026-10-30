import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/pages/splash_page.dart';
import 'presentation/pages/login_page.dart';
import 'presentation/pages/register_page.dart';
import 'presentation/pages/otp_page.dart';
import 'presentation/pages/invite_page.dart';

/// Auth modulunun disa actigi TEK yuzey. Bu rotalar kabuk (shell) DISINDA,
/// en ust seviyede yasar.
class AuthRoutes {
  AuthRoutes._();
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const otp = '/otp';

  /// Davet koduyla giris (ekip arkadasi daveti). Davet mailindeki buton
  /// buraya `?email=` ile gelir.
  static const invite = '/invite';

  /// Oturum yokken acilabilen, oturum varken terk edilen sayfalar.
  static const guestPages = {login, register, otp, invite};
}

/// Kabuk disindaki ust-seviye auth rotalari.
List<RouteBase> authRoutes() => [
      GoRoute(
          path: AuthRoutes.splash,
          pageBuilder: (_, s) => fadePage(s, const SplashPage())),
      GoRoute(
          path: AuthRoutes.login,
          pageBuilder: (_, s) => fadePage(s, const LoginPage())),
      GoRoute(
          path: AuthRoutes.register,
          pageBuilder: (_, s) => fadePage(s, const RegisterPage())),
      GoRoute(
        path: AuthRoutes.otp,
        pageBuilder: (_, s) =>
            fadePage(s, OtpPage(email: (s.extra as String?) ?? '')),
      ),
      GoRoute(
        path: AuthRoutes.invite,
        pageBuilder: (_, s) => fadePage(
            s, InvitePage(email: s.uri.queryParameters['email'] ?? '')),
      ),
    ];

String _withFrom(String path, String? from, [Map<String, String>? extra]) {
  final q = {...?extra, if (from != null) 'from': from};
  return q.isEmpty ? path : Uri(path: path, queryParameters: q).toString();
}

extension AuthNav on BuildContext {
  /// Giris sonrasi donulecek hedef (`?from=`); auth sayfalari arasinda tasinir.
  String? get resumeFrom => GoRouterState.of(this).uri.queryParameters['from'];

  void goLogin() => go(AuthRoutes.login);
  void pushRegister({String? from}) =>
      push(_withFrom(AuthRoutes.register, from));
  void goOtp(String email, {String? from}) =>
      go(_withFrom(AuthRoutes.otp, from), extra: email);
  void goInvite({String? email, String? from}) => go(_withFrom(
      AuthRoutes.invite,
      from,
      email == null || email.isEmpty ? null : {'email': email}));
}
