import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../features/activity/activity_module.dart';
import '../../features/assistant/assistant_module.dart';
import '../../features/auth/auth_module.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/onboarding/logic/onboarding_cubit.dart';
import '../../features/onboarding/onboarding_module.dart';
import '../../features/calendar/calendar_module.dart';
import '../../features/dashboard/dashboard_module.dart';
import '../../features/documents/documents_module.dart';
import '../../features/settings/settings_module.dart';
import '../../features/signing/signing_module.dart';
import '../../features/tasks/tasks_module.dart';
import '../../features/partners/partners_module.dart';
import '../../features/products/products_module.dart';
import '../../features/bundles/bundles_module.dart';
import '../../features/entitlements/entitlements_module.dart';
import '../../features/leads/leads_module.dart';
import '../../features/notifications/notifications_module.dart';
import '../../features/visits/visits_module.dart';
import '../../features/survey/survey_module.dart';
import '../../features/orders/orders_module.dart';
import '../../features/payments/payments_module.dart';
import '../../features/returns/returns_module.dart';
import '../../features/warehouses/warehouses_module.dart';
import '../../features/stock/stock_module.dart';
import '../../features/crud/crud_module.dart';
import '../shell/app_shell.dart';
import 'route_reload.dart';

/// Composition root: yalnizca modullerin rota agaclarini TOPLAR.
/// Hicbir modul-ici path burada tanimli DEGILDIR — her modul kendi
/// `<modul>_module.dart` dosyasinda rotalarini ve navigasyon API'sini acar.
const _authPages = AuthRoutes.guestPages;

/// Sayfa yenilemede/derin baglantida hedef yolu koru. Hedef, kabuk disi
/// rotalar (splash -> login -> register/invite -> otp) boyunca `?from=` ile tasinir;
/// oturum dogrulaninca oraya donulur. Yalnizca /home altindaki ic yollar
/// hedef olabilir; gerisi (auth/onboarding, harici URL, bozuk deger) /home.
String? _validResume(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  final path = Uri.tryParse(from)?.path;
  if (path == null) return null;
  final inShell =
      path == HomeRoutes.home || path.startsWith('${HomeRoutes.home}/');
  return inShell ? from : null;
}

/// [current] konumundan tasinacak hedef: kabuk disi bir sayfadaysak onun
/// `from` parametresi, kabuk icindeysek konumun kendisi.
String? _resumeTargetOf(Uri current) {
  final outside = current.path == AuthRoutes.splash ||
      current.path == OnboardingRoutes.main ||
      _authPages.contains(current.path);
  return _validResume(
      outside ? current.queryParameters['from'] : current.toString());
}

String _withFrom(String path, String? from) => from == null
    ? path
    : Uri(path: path, queryParameters: {'from': from}).toString();

/// Derin baglantiyla acilan oturumsuz sayfa (or. davet mailindeki
/// `/invite?email=`) splash'ten gecerken `?next=` ile korunur. Splash'teki
/// `next` yalniz [AuthRoutes.guestPages] yollarindan biriyse kabul edilir.
String? _guestNextOf(Uri splash) {
  if (splash.path != AuthRoutes.splash) return null;
  final next = splash.queryParameters['next'];
  if (next == null || !next.startsWith('/') || next.startsWith('//')) {
    return null;
  }
  final path = Uri.tryParse(next)?.path;
  return AuthRoutes.guestPages.contains(path) ? next : null;
}

/// Oturum durumu bilinmiyorken gidilecek splash adresi.
String splashLocationFor(Uri current) {
  if (_authPages.contains(current.path) && current.path != AuthRoutes.login) {
    return Uri(
        path: AuthRoutes.splash,
        queryParameters: {'next': current.toString()}).toString();
  }
  return _withFrom(AuthRoutes.splash, _resumeTargetOf(current));
}

/// Oturum yokken gidilecek login adresi (hedef korunur). Splash'e derin
/// baglantiyla gelinmis bir oturumsuz sayfa tasiniyorsa oraya gidilir.
String loginLocationFor(Uri current) =>
    _guestNextOf(current) ??
    _withFrom(AuthRoutes.login, _resumeTargetOf(current));

/// Oturum dogrulaninca (splash veya auth sayfasindan) donulecek adres.
String resumeLocation(Uri current) =>
    _resumeTargetOf(current) ?? HomeRoutes.home;

GoRouter createRouter(AuthCubit authCubit, OnboardingCubit onboardingCubit) {
  return GoRouter(
    initialLocation: AuthRoutes.splash,
    refreshListenable:
        _GoRouterRefreshStream(authCubit.stream, onboardingCubit.stream),
    redirect: (context, state) {
      final authStatus = authCubit.state.status;
      final onboardingState = onboardingCubit.state;
      final loc = state.matchedLocation;

      // Musterinin imza linki oturum/onboarding gerektirmez: hic yonlendirme yok.
      if (SigningRoutes.isPublic(state.uri.path)) return null;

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
        return _authPages.contains(loc) ? null : loginLocationFor(state.uri);
      }
      if (loc == AuthRoutes.splash || _authPages.contains(loc)) {
        return resumeLocation(state.uri);
      }
      return null;
    },
    routes: [
      // Kabuk disindaki ust-seviye rotalar (splash/login/register/otp/onboarding).
      ...authRoutes(),
      ...onboardingRoutes(),
      ...signingRoutes(),
      // Kabuk + /home; tum moduller /home'un ALTINA eklenir.
      // Ozel rotalar once, generic CRUD (m/:key) EN SONDA.
      ShellRoute(
        observers: [appRevealObserver],
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          homeRoute([
            ...settingsRoutes(),
            ...notificationRoutes(),
            ...calendarRoutes(),
            ...activityRoutes(),
            ...assistantRoutes(),
            ...documentRoutes(),
            ...taskRoutes(),
            ...partnerRoutes(),
            ...productRoutes(),
            ...bundleRoutes(),
            ...serialRoutes(),
            ...leadRoutes(),
            ...visitRoutes(),
            ...surveyRoutes(),
            ...orderRoutes(),
            ...paymentRoutes(),
            ...returnRoutes(),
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
  _GoRouterRefreshStream(
      Stream<dynamic> authStream, Stream<dynamic> onboardingStream) {
    notifyListeners();
    _authSub = authStream.asBroadcastStream().listen((_) => notifyListeners());
    _onboardingSub =
        onboardingStream.asBroadcastStream().listen((_) => notifyListeners());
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
