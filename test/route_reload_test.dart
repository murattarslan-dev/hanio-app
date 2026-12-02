import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:hanio_app/core/router/route_reload.dart';
import 'package:hanio_app/core/router/route_transitions.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'support/l10n_app.dart';

/// Gercek uygulamanin rota yapisini (ShellRoute + /home altinda nested
/// liste -> detay) taklit eder ve liste sayfasinin, ustundeki detay/form
/// KAPANIP tekrar gorunur oldugunda yenilendigini (onReappear tetiklendigini)
/// dogrular. Bug'in kok nedeni buydu: `context.go` ile geri donuldugunde liste
/// stack'te canli kaldigi icin BlocProvider yeniden calismiyor ve liste bayat
/// kaliyordu.
void main() {
  GoRouter buildRouter(FutureOr<void> Function(BuildContext) onReappear) =>
      GoRouter(
        initialLocation: '/home/list',
        routes: [
          ShellRoute(
            observers: [appRevealObserver],
            builder: (context, state, child) => child,
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (_, s) =>
                    fadePage(s, const Scaffold(body: Text('home'))),
                routes: [
                  GoRoute(
                    path: 'list',
                    pageBuilder: (_, s) => fadePage(
                      s,
                      RouteReloadListener(
                        onReappear: onReappear,
                        child: const Scaffold(body: Text('list')),
                      ),
                      key: 'list',
                    ),
                    routes: [
                      GoRoute(
                        path: 'detail',
                        pageBuilder: (_, s) => fadePage(
                            s, const Scaffold(body: Text('detail')),
                            key: 'detail'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      );

  testWidgets(
      'liste, detaydan context.go ile donunce yenilenir; push aninda yenilenmez',
      (tester) async {
    var reappearCount = 0;
    final router = buildRouter((_) => reappearCount++);
    await tester.pumpWidget(MaterialApp.router(
        localizationsDelegates: testLocalizationsDelegates,
        locale: testLocale,
        supportedLocales: const [testLocale],
        routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('list'), findsOneWidget);
    expect(reappearCount, 0,
        reason: 'ilk gosterimde onReappear tetiklenmemeli');

    router.go('/home/list/detail');
    await tester.pumpAndSettle();
    expect(find.text('detail'), findsOneWidget);
    expect(reappearCount, 0, reason: 'detaya giderken (push) yenilenmemeli');

    router.go('/home/list');
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(reappearCount, greaterThanOrEqualTo(1),
        reason: 'context.go ile listeye donulunce liste yenilenmeli');
  });

  testWidgets(
      'liste, detaydan context.pop (appbar/donanim geri) ile donunce yenilenir',
      (tester) async {
    var reappearCount = 0;
    final router = buildRouter((_) => reappearCount++);
    await tester.pumpWidget(MaterialApp.router(
        localizationsDelegates: testLocalizationsDelegates,
        locale: testLocale,
        supportedLocales: const [testLocale],
        routerConfig: router));
    await tester.pumpAndSettle();

    router.go('/home/list/detail');
    await tester.pumpAndSettle();
    expect(reappearCount, 0);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(reappearCount, greaterThanOrEqualTo(1),
        reason: 'pop ile geri donunce liste yenilenmeli');
  });

  testWidgets(
      'onReappear Future donerken ilerleme cubugu gorunur, bitince kaybolur',
      (tester) async {
    final completer = Completer<void>();
    final router = buildRouter((_) => completer.future);
    // _TopRefreshBar palette (accent) kullaniyor -> tema sart.
    await tester.pumpWidget(MaterialApp.router(
        localizationsDelegates: testLocalizationsDelegates,
        locale: testLocale,
        supportedLocales: const [testLocale],
        routerConfig: router,
        theme: AppTheme.light()));
    await tester.pumpAndSettle();

    // Baslangicta yenileme yok -> cubuk yok.
    expect(find.byType(LinearProgressIndicator), findsNothing);

    router.go('/home/list/detail');
    await tester.pumpAndSettle();
    router
        .go('/home/list'); // geri don -> onReappear tetiklenir, Future bekliyor
    await tester.pump();

    // Future daha tamamlanmadi -> ilerleme cubugu GORUNUR.
    expect(find.byType(LinearProgressIndicator), findsOneWidget,
        reason: 'yenileme suruyorken ilerleme cubugu gorunmeli');

    completer.complete();
    await tester.pumpAndSettle();

    // Yenileme bitti -> cubuk kaybolur.
    expect(find.byType(LinearProgressIndicator), findsNothing,
        reason: 'yenileme bitince ilerleme cubugu kaybolmali');
  });
}
