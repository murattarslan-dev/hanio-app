import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_module.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/onboarding/onboarding_module.dart';
import '../../features/dashboard/dashboard_module.dart';
import '../../features/documents/documents_module.dart';
import '../../features/settings/settings_module.dart';
import '../../features/tasks/tasks_module.dart';
import '../../features/partners/partners_module.dart';
import '../../features/products/products_module.dart';
import '../../features/leads/leads_module.dart';
import '../../features/visits/visits_module.dart';
import '../../features/survey/survey_module.dart';
import '../../features/orders/orders_module.dart';
import '../../features/payments/payments_module.dart';
import '../../features/warehouses/warehouses_module.dart';
import '../../features/stock/stock_module.dart';
import '../../features/crud/crud_module.dart';
import '../shell/app_shell.dart';
import 'route_reload.dart';

/// Composition root: yalnizca modullerin rota agaclarini TOPLAR.
/// Hicbir modul-ici path burada tanimli DEGILDIR — her modul kendi
/// `<modul>_module.dart` dosyasinda rotalarini ve navigasyon API'sini acar.
const _authPages = {AuthRoutes.login, AuthRoutes.register, AuthRoutes.otp};

GoRouter createRouter(AuthCubit authCubit) {
  return GoRouter(
    initialLocation: AuthRoutes.splash,
    refreshListenable: _GoRouterRefreshStream(authCubit.stream),
    redirect: (context, state) {
      final status = authCubit.state.status;
      final loc = state.matchedLocation;

      if (status == AuthStatus.unknown) {
        return loc == AuthRoutes.splash ? null : AuthRoutes.splash;
      }
      if (status == AuthStatus.unauthenticated) {
        return _authPages.contains(loc) ? null : AuthRoutes.login;
      }
      if (loc == AuthRoutes.splash || _authPages.contains(loc)) return HomeRoutes.home;
      return null;
    },
    routes: [
      // Kabuk disindaki ust-seviye rotalar (splash/login/register/otp/onboarding).
      ...authRoutes(),
      ...onboardingRoutes(),
      // Kabuk + /home; tum moduller /home'un ALTINA eklenir.
      // Ozel rotalar once, generic CRUD (m/:key) EN SONDA.
      ShellRoute(
        observers: [appRevealObserver],
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          homeRoute([
            ...settingsRoutes(),
            ...documentRoutes(),
            ...taskRoutes(),
            ...partnerRoutes(),
            ...productRoutes(),
            ...leadRoutes(),
            ...visitRoutes(),
            ...surveyRoutes(),
            ...orderRoutes(),
            ...paymentRoutes(),
            ...warehouseRoutes(),
            ...stockRoutes(),
            ...crudRoutes(),
          ]),
        ],
      ),
    ],
  );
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
