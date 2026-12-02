import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/shell/shell_actions.dart';

void main() {
  group('shellShowsHub', () {
    test('ana sayfa ve modul listeleri', () {
      for (final p in [
        '/home',
        '/home/m/orders',
        '/home/m/customers',
        '/home/m/payments',
        '/home/m/payments/checks',
        '/home/m/payments/cash-accounts',
        '/home/stock-movements',
        '/home/m/any-crud',
      ]) {
        expect(shellShowsHub(p), isTrue, reason: p);
      }
    });

    test('detay, form ve ayar ekranlarinda yok', () {
      for (final p in [
        '/home/m/orders/new',
        '/home/m/orders/abc',
        '/home/m/orders/abc/edit',
        '/home/m/payments/checks/x',
        '/home/m/payments/new',
        '/home/settings',
        '/home/team',
      ]) {
        expect(shellShowsHub(p), isFalse, reason: p);
      }
    });
  });

  testWidgets(
      'liste eylemi yalniz kendi konumunda; detay acikken listeninki gorunmez',
      (tester) async {
    final registry = ShellActions();
    final router = GoRouter(initialLocation: '/home/m/orders', routes: [
      GoRoute(
        path: '/home/m/orders',
        builder: (_, __) => ShellAppBarActions(
          actions: () => [ShellAddAction(onPressed: () {})],
          child: const Text('LISTE'),
        ),
        routes: [
          GoRoute(
              path: ':id',
              builder: (_, s) => Text('DETAY ${s.pathParameters['id']}'))
        ],
      ),
    ]);
    await tester.pumpWidget(ShellActionsScope(
      actions: registry,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    expect(registry.actionsFor('/home/m/orders').single, isA<ShellAddAction>());

    router.go('/home/m/orders/42');
    await tester.pumpAndSettle();
    expect(find.text('DETAY 42'), findsOneWidget);
    expect(registry.actionsFor('/home/m/orders/42'), isEmpty);

    router.go('/home/m/orders');
    await tester.pumpAndSettle();
    expect(registry.actionsFor('/home/m/orders'), hasLength(1));
  });

  testWidgets('sayfa kaldirilinca eylem silinir', (tester) async {
    final registry = ShellActions();
    final router = GoRouter(initialLocation: '/a', routes: [
      GoRoute(
        path: '/a',
        builder: (_, __) => ShellAppBarActions(
            actions: () => [const Icon(Icons.add)], child: const Text('A')),
      ),
      GoRoute(path: '/b', builder: (_, __) => const Text('B')),
    ]);
    await tester.pumpWidget(ShellActionsScope(
        actions: registry, child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(registry.actionsFor('/a'), hasLength(1));

    router.go('/b');
    await tester.pumpAndSettle();
    expect(registry.actionsFor('/a'), isEmpty);
  });
}
