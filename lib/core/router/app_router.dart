import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_module.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/onboarding/logic/onboarding_cubit.dart';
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

/// Sayfa yenilemede/derin baglantida hedef yolu koru: oturum durumu henuz
/// bilinmiyorken splash'e giderken hedef `?from=` ile tasinir, oturum
/// dogrulaninca oraya donulur. Kabuk disi rotalar (splash/auth/onboarding)
/// hedef olamaz; bunlar ve gecersiz degerler /home'a duser.
String splashLocationFor(Uri target) {
  final from = target.toString();
  if (target.path == AuthRoutes.splash || from.isEmpty) return AuthRoutes.splash;
  return Uri(path: AuthRoutes.splash, queryParameters: {'from': from}).toString();
}

String afterSplashLocation(Uri splashUri) {
  final from = splashUri.queryParameters['from'];
  if (from == null || !from.startsWith('/') || from.startsWith('//')) return HomeRoutes.home;
  final path = Uri.tryParse(from)?.path;
  if (path == null ||
      path == AuthRoutes.splash ||
      path == OnboardingRoutes.main ||
      _authPages.contains(path) ||
      !path.startsWith(HomeRoutes.home)) {
    return HomeRoutes.home;
  }
  return from;
}

GoRouter createRouter(AuthCubit authCubit, OnboardingCubit onboardingCubit) {
  return GoRouter(
    initialLocation: AuthRoutes.splash,
    refreshListenable: _GoRouterRefreshStream(authCubit.stream, onboardingCubit.stream),
    redirect: (context, state) {
      final authStatus = authCubit.state.status;
      final onboardingState = onboardingCubit.state;
      final loc = state.matchedLocation;

      // Onboarding kontrolu auth durumundan bagimsiz, en ustte. Kullanici
      // zaten /onboarding'deyse auth kontrolune DUSMEDEN burada kal; aksi
      // halde /onboarding -> /login -> /onboarding dongusu olusur.
      if (onboardingState is OnboardingNotSeen) {
        return loc == OnboardingRoutes.main ? null : OnboardingRoutes.main;
      }

      if (authStatus == AuthStatus.unknown) {
        return loc == AuthRoutes.splash ? null : splashLocationFor(state.uri);
      }
      if (authStatus == AuthStatus.unauthenticated) {
        return _authPages.contains(loc) ? null : AuthRoutes.login;
      }
      if (loc == AuthRoutes.splash) return afterSplashLocation(state.uri);
      if (_authPages.contains(loc)) return HomeRoutes.home;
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
  _GoRouterRefreshStream(Stream<dynamic> authStream, Stream<dynamic> onboardingStream) {
    notifyListeners();
    _authSub = authStream.asBroadcastStream().listen((_) => notifyListeners());
    _onboardingSub = onboardingStream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _authSub;
  late final StreamSubscription<dynamic> _onboardingSub;

  @override
  void dispose() {
    _authSub.cancel();
    _onboardingSub.cancel();
    super.dispose();
  }
}
