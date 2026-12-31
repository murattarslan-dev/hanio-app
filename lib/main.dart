import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/env.dart';
import 'core/device/device_info.dart';
import 'core/di/locator.dart';
import 'core/network/dio_client.dart';
import 'core/push/push_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart' show AppTheme, AppPaletteX;
import 'core/update/force_update.dart';
import 'core/update/force_update_gate.dart';
import 'features/assistant/data/assistant_repository.dart';
import 'features/assistant/data/audio_output.dart';
import 'features/assistant/logic/assistant_cubit.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/logic/auth_cubit.dart';
import 'features/notifications/data/notification_repository.dart';
import 'features/notifications/logic/notification_target.dart';
import 'features/notifications/logic/unread_badge_cubit.dart';
import 'features/onboarding/logic/onboarding_cubit.dart';
import 'features/settings/logic/settings_cubit.dart';
import 'l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web'de URL'lerden # kaldir (path-based routing). Cloudflare Pages SPA
  // fallback icin web/_redirects gerekir. Mobilde no-op.
  if (kIsWeb) usePathUrlStrategy();
  debugPrint('[hanio] API base: ${Env.baseUrl}');
  final deviceHeaders = await collectDeviceHeaders();
  await setupLocator(deviceHeaders);

  final prefs = await SharedPreferences.getInstance();
  final authCubit = AuthCubit(sl<AuthRepository>());
  final onboardingCubit = OnboardingCubit(sl());
  // Refresh basarisiz olunca oturumu kapat.
  sl<DioClient>().onSessionExpired = authCubit.sessionExpired;
  // Eski surum (426): guncelleme ekranini ac.
  sl<DioClient>().onUpgradeRequired = ForceUpdate.trigger;

  final router = createRouter(authCubit, onboardingCubit);
  // Kabuktaki zil rozeti (okunmamis bildirim sayisi).
  final unreadBadge = UnreadBadgeCubit();
  // Asistan sohbeti: ekran degisince de durur; kaynagi sunucudur.
  final assistant = AssistantCubit(AssistantRepository(), DeviceAudioOutput())
    ..onDisabled = authCubit.refreshUser;
  bool loggedIn() => authCubit.state.status == AuthStatus.authenticated;

  // Push (FCM): Firebase ayarliysa baslat; oturum acilinca token API'ye kaydedilir.
  final push = sl<PushService>();
  await push.init();
  authCubit.stream.listen((s) {
    final u = s.user;
    // Cikista ve kullanici / sirket degisince sohbet silinir.
    assistant.bindUser(u == null ? null : '${u.companyId}/${u.id}');
    // Kodla giris yanitinda sirket bayraklari yok: /auth/me'den tamamlanir.
    if (u != null && u.assistantEnabled == null) authCubit.refreshUser();
    if (s.status == AuthStatus.authenticated && s.user != null) {
      push.onLoggedIn(s.user!.id);
      unreadBadge.refresh();
    } else if (s.status == AuthStatus.unauthenticated) {
      push.onLoggedOut();
      unreadBadge.clear();
    }
  });
  // Dokunulan bildirim: kutudaki kayitla ayni hedef eslemesi. Oturum yoksa
  // router girise yonlendirir, giristen sonra hedefe doner (?from=).
  push.opened.listen((data) {
    router.go(notificationLocation(notificationTargetFromData(data)));
    final id = data['notification_id'];
    if (id != null && loggedIn()) {
      NotificationRepository()
          .markRead(id)
          .then(unreadBadge.set, onError: (_) {});
    }
  });
  push.foreground.listen((_) {
    if (loggedIn()) unreadBadge.refresh();
  });
  // Uygulama one gelince rozeti tazele (arka planda bildirim gelmis olabilir).
  AppLifecycleListener(onResume: () {
    if (loggedIn()) unreadBadge.refresh();
  });

  runApp(HanioApp(
      authCubit: authCubit,
      onboardingCubit: onboardingCubit,
      settingsCubit: SettingsCubit(prefs),
      unreadBadge: unreadBadge,
      assistant: assistant,
      router: router));
  // Uygulama kapaliyken dokunulan bildirim (Android): ilk kareden sonra ac.
  WidgetsBinding.instance
      .addPostFrameCallback((_) => push.deliverInitialMessage());
}

class HanioApp extends StatelessWidget {
  const HanioApp(
      {super.key,
      required this.authCubit,
      required this.onboardingCubit,
      required this.settingsCubit,
      required this.unreadBadge,
      required this.assistant,
      required this.router});

  final AuthCubit authCubit;
  final OnboardingCubit onboardingCubit;
  final SettingsCubit settingsCubit;
  final UnreadBadgeCubit unreadBadge;
  final AssistantCubit assistant;
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: authCubit),
        BlocProvider.value(value: onboardingCubit),
        BlocProvider.value(value: settingsCubit),
        BlocProvider.value(value: unreadBadge),
        BlocProvider.value(value: assistant),
      ],
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, settings) {
          return MaterialApp.router(
            // Web'de tab basligi zengin (SEO); mobilde gorev yoneticisi sade.
            onGenerateTitle: (ctx) =>
                kIsWeb ? ctx.l10n.coreAppTitleWeb : 'Hanio',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            routerConfig: router,
            // Onplanda gelen push bildirimleri SnackBar olarak buraya duser.
            scaffoldMessengerKey: PushService.messengerKey,
            // Uygulama Turkce: tarih/saat secicileri, "Tamam/Iptal" ve
            // haftanin pazartesiden baslamasi bu ayardan gelir.
            locale: const Locale('tr', 'TR'),
            supportedLocales: const [Locale('tr', 'TR')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            // Zemin + saman kagidi dokusu tum ekranlarin ARKASINDA
            // (scaffold'lar saydam; doku her ekranda gorunur). Koyu temada
            // doku yok, duz koyu gri zemin.
            builder: (context, child) {
              // Context'siz kod (form dogrulayicilari, apiErrorMessage) etkin
              // dili buradan okur.
              setL10nCurrent(Localizations.of<AppLocalizations>(
                  context, AppLocalizations));
              final palette = context.palette;
              final isDark = Theme.of(context).brightness == Brightness.dark;
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.background,
                  image: DecorationImage(
                    image: AssetImage(isDark
                        ? 'assets/textures/hay_dark.png'
                        : 'assets/textures/hay.png'),
                    repeat: ImageRepeat.repeat,
                  ),
                ),
                // Flutter 3.47+: Material material_ui paketinde. Henuz eski
                // package:flutter/material.dart kullanan bagimliliklar
                // (printing PdfPreview, fl_chart, flutter_map, mobile_scanner,
                // go_router hata sayfasi) tema ve yerellestirmeyi bu kopruden
                // alir. Hepsi material_ui'a gecince kaldirilir.
                // ignore: deprecated_member_use
                child: MaterialUiCompatibilityBridge(
                  // Zorunlu guncellemede uygulamanin ustune engelleyici ekran.
                  child:
                      ForceUpdateGate(child: child ?? const SizedBox.shrink()),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
