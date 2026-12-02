import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/shell/hub_inset.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';

Widget _app(Widget child, {double hub = 0}) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: HubInset(height: hub, child: child)),
    );

void main() {
  group('HanioBottomBar', () {
    testWidgets('hub varken icerik hub seridinin ustunde kalir',
        (tester) async {
      await tester.pumpWidget(_app(
        const Column(children: [
          Expanded(child: SizedBox()),
          HanioBottomBar(child: SizedBox(key: Key('icerik'), height: 40)),
        ]),
        hub: 82,
      ));
      final screen = tester.getSize(find.byType(Scaffold));
      final content = tester.getRect(find.byKey(const Key('icerik')));
      // icerigin alti: ekran - (hub seridi 82 + alt ic bosluk 10)
      expect(content.bottom, screen.height - 82 - 10);
    });

    testWidgets('hub yokken (klavye acik / genis) yalniz ic bosluk',
        (tester) async {
      await tester.pumpWidget(_app(
        const Column(children: [
          Expanded(child: SizedBox()),
          HanioBottomBar(child: SizedBox(key: Key('icerik'), height: 40)),
        ]),
      ));
      final screen = tester.getSize(find.byType(Scaffold));
      expect(tester.getRect(find.byKey(const Key('icerik'))).bottom,
          screen.height - 10);
    });

    testWidgets('HubInset.of: kabuk disinda 0', (tester) async {
      late double v;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
        v = HubInset.of(c);
        return const SizedBox();
      })));
      expect(v, 0);
    });
  });

  group('HanioPager', () {
    testWidgets('sayac ve sayfa; sinirda oklar pasif', (tester) async {
      final pages = <int>[];
      await tester.pumpWidget(_app(
          HanioPager(page: 1, pageSize: 20, total: 45, onPage: pages.add)));

      expect(find.text('1–20 / 45'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.tap(find.byIcon(Icons.chevron_right));
      expect(pages, [2]);
    });

    testWidgets('son sayfada aralik toplamla sinirli, kayit yoksa gizli',
        (tester) async {
      await tester.pumpWidget(_app(HanioPager(
          page: 3, pageSize: 20, total: 45, onPage: (_) {}, noun: 'sipariş')));
      expect(find.text('41–45 / 45 sipariş'), findsOneWidget);

      await tester.pumpWidget(
          _app(HanioPager(page: 1, pageSize: 20, total: 0, onPage: (_) {})));
      expect(find.byType(IconButton), findsNothing);
    });
  });
}
