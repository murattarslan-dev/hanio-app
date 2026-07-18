import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/logic/auth_cubit.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/otp_page.dart';
import '../../features/dashboard/presentation/pages/home_page.dart';

const _authPages = {'/login', '/register', '/otp'};

GoRouter createRouter(AuthCubit authCubit) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _GoRouterRefreshStream(authCubit.stream),
    redirect: (context, state) {
      final status = authCubit.state.status;
      final loc = state.matchedLocation;

      if (status == AuthStatus.unknown) {
        return loc == '/splash' ? null : '/splash';
      }
      if (status == AuthStatus.unauthenticated) {
        return _authPages.contains(loc) ? null : '/login';
      }
      // authenticated
      if (loc == '/splash' || _authPages.contains(loc)) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (_, s) => _fade(s, const SplashPage())),
      GoRoute(path: '/login', pageBuilder: (_, s) => _fade(s, const LoginPage())),
      GoRoute(path: '/register', pageBuilder: (_, s) => _fade(s, const RegisterPage())),
      GoRoute(
        path: '/otp',
        pageBuilder: (_, s) => _fade(s, OtpPage(email: (s.extra as String?) ?? '')),
      ),
      GoRoute(path: '/home', pageBuilder: (_, s) => _fade(s, const HomePage())),
    ],
  );
}

/// Buyuyerek gelen varsayilan gecis yerine yumusak fade (paylasilan sol panel
/// sabit gorunsun diye).
CustomTransitionPage<void> _fade(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// Cubit stream'ini GoRouter'in dinleyebilecegi Listenable'a cevirir.
class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _sub = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
