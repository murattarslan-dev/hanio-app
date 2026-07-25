import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/pages/splash_page.dart';
import 'presentation/pages/login_page.dart';
import 'presentation/pages/register_page.dart';
import 'presentation/pages/otp_page.dart';

/// Auth modulunun disa actigi TEK yuzey. Bu rotalar kabuk (shell) DISINDA,
/// en ust seviyede yasar.
class AuthRoutes {
  AuthRoutes._();
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const otp = '/otp';
}

/// Kabuk disindaki ust-seviye auth rotalari.
List<RouteBase> authRoutes() => [
      GoRoute(path: AuthRoutes.splash, pageBuilder: (_, s) => fadePage(s, const SplashPage())),
      GoRoute(path: AuthRoutes.login, pageBuilder: (_, s) => fadePage(s, const LoginPage())),
      GoRoute(path: AuthRoutes.register, pageBuilder: (_, s) => fadePage(s, const RegisterPage())),
      GoRoute(
        path: AuthRoutes.otp,
        pageBuilder: (_, s) => fadePage(s, OtpPage(email: (s.extra as String?) ?? '')),
      ),
    ];

extension AuthNav on BuildContext {
  void goLogin() => this.go(AuthRoutes.login);
  void pushRegister() => this.push(AuthRoutes.register);
  void goOtp(String email) => this.go(AuthRoutes.otp, extra: email);
}
