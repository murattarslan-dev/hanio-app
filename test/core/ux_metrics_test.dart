import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/analytics/ux_metrics.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/confirm_dialog.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';

class _Rec implements UxMetricsSink {
  final events = <(String, Map<String, Object>)>[];
  @override
  void record(String event, Map<String, Object> props) =>
      events.add((event, props));
}

class _Boom implements UxMetricsSink {
  @override
  void record(String event, Map<String, Object> props) => throw StateError('x');
}

void main() {
  late _Rec rec;
  setUp(() => UxMetrics.sink = rec = _Rec());

  testWidgets('tekrar dene ve filtre temizle olay yazar', (t) async {
    var retried = 0, cleared = 0;
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: ListView(children: [
          HanioError(message: 'x', onRetry: () => retried++),
          HanioNoResults(onClear: () => cleared++),
        ]),
      ),
    ));
    await t.tap(find.text('Tekrar dene'));
    await t.tap(find.text('Filtreleri temizle'));
    expect((retried, cleared), (1, 1));
    expect(rec.events.map((e) => e.$1), ['error_retry', 'no_results_clear']);
  });

  testWidgets('kirli form onayi sonucu olcer, kisisel veri yok', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })));
    final f = confirmDiscardChanges(ctx);
    await t.pumpAndSettle();
    await t.tap(find.text('Düzenlemeye dön'));
    await t.pumpAndSettle();
    expect(await f, isFalse);
    expect(rec.events.map((e) => e.$1),
        ['confirm_action', 'form_discard_cancelled']);
    expect(rec.events.first.$2, {'destructive': true, 'confirmed': false});
  });

  test('olcum hatasi akisi bozmaz', () {
    UxMetrics.sink = _Boom();
    expect(() => UxMetrics.errorRetry(), returnsNormally);
  });
}
