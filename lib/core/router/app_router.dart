import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../config/module_registry.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/otp_page.dart';
import '../../features/auth/presentation/pages/sessions_page.dart';
import '../../features/crud/presentation/crud_module_page.dart';
import '../../features/tasks/presentation/tasks_list_page.dart';
import '../../features/tasks/presentation/task_detail_page.dart';
import '../../features/partners/presentation/partners_list_page.dart';
import '../../features/partners/presentation/partner_detail_page.dart';
import '../../features/products/presentation/products_list_page.dart';
import '../../features/products/presentation/product_detail_page.dart';
import '../../features/dashboard/presentation/pages/home_page.dart';
import '../shell/app_shell.dart';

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
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', pageBuilder: (_, s) => _fade(s, const HomePage())),
          GoRoute(path: '/sessions', pageBuilder: (_, s) => _fade(s, const SessionsPage())),
          // Gorevler: ozel (dedicated) ekranlar — generic /m/:key'den ONCE.
          GoRoute(
            path: '/m/tasks',
            pageBuilder: (_, s) => _fade(s, const TasksListPage(), pageKey: const ValueKey('m-tasks')),
          ),
          GoRoute(
            path: '/m/tasks/:id',
            pageBuilder: (_, s) => _fade(s, TaskDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('task-${s.pathParameters['id']}')),
          ),
          // Partnerler: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/customers',
            pageBuilder: (_, s) =>
                _fade(s, const PartnersListPage(), pageKey: const ValueKey('m-customers')),
          ),
          GoRoute(
            path: '/m/customers/:id',
            pageBuilder: (_, s) => _fade(s, PartnerDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('partner-${s.pathParameters['id']}')),
          ),
          // Urunler: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/products',
            pageBuilder: (_, s) =>
                _fade(s, const ProductsListPage(), pageKey: const ValueKey('m-products')),
          ),
          GoRoute(
            path: '/m/products/:id',
            pageBuilder: (_, s) => _fade(s, ProductDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('product-${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/m/:key',
            pageBuilder: (_, s) {
              final key = s.pathParameters['key'] ?? '';
              final cfg = moduleByKey(key);
              final child = cfg == null
                  ? const _NotFound()
                  : CrudModulePage(key: ValueKey('m-$key'), config: cfg);
              // Her modul icin benzersiz page key -> gecişte sayfa+cubit yeniden kurulur.
              return _fade(s, child, pageKey: ValueKey('m-$key'));
            },
          ),
        ],
      ),
    ],
  );
}

CustomTransitionPage<void> _fade(GoRouterState state, Widget child, {LocalKey? pageKey}) {
  return CustomTransitionPage<void>(
    key: pageKey ?? state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Modul bulunamadi')));
  }
}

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
