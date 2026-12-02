import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/signature_pad.dart';

void main() {
  // Imza alani, ustundeki surukleme hareketlerinden (alt sayfanin "asagi
  // cekince kapan"i, sayfa kaydirma) once kazanmali: asagi dogru cizgi
  // sayfayi kapatmamali / kaydirmamali, imza olarak cizilmeli.

  testWidgets('alt sayfada asagi dogru cizim sayfayi kapatmaz', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSignaturePadSheet(context),
            child: const Text('ac'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('ac'));
    await tester.pumpAndSettle();
    expect(find.byType(SignaturePad), findsOneWidget);

    // Alanin ust kismindan asagi dogru hizli bir cizgi.
    final pad = tester.getRect(find.byType(SignaturePad));
    await tester.flingFrom(
        pad.topCenter + const Offset(0, 20), const Offset(0, 140), 1500);
    await tester.pumpAndSettle();

    expect(find.byType(SignaturePad), findsOneWidget,
        reason: 'sayfa kapanmamali');
    expect(find.text('Buraya imzalayın'), findsNothing,
        reason: 'cizgi kaydedilmeli');
  });

  testWidgets('kaydirilabilir sayfada dikey cizim listeyi kaydirmaz',
      (tester) async {
    final pad = SignaturePadController();
    final scroll = ScrollController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: ListView(controller: scroll, children: [
          const SizedBox(height: 200),
          SignaturePad(controller: pad),
          const SizedBox(height: 1200),
        ]),
      ),
    ));

    final rect = tester.getRect(find.byType(SignaturePad));
    await tester.dragFrom(
        rect.topCenter + const Offset(0, 20), const Offset(0, 120));
    await tester.pumpAndSettle();

    expect(scroll.offset, 0, reason: 'liste kaymamali');
    expect(pad.isEmpty, isFalse, reason: 'dikey cizgi kaydedilmeli');

    // Alanin disindan surukleyince liste yine kayar.
    await tester.dragFrom(const Offset(400, 100), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
  });
}
