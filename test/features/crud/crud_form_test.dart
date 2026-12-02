import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/crud/model/field_def.dart';
import 'package:hanio_app/features/crud/model/module_config.dart';
import 'package:hanio_app/features/crud/presentation/widgets/crud_form.dart';

import '../../support/l10n_app.dart';

ModuleConfig _cfg({bool canWrite = true}) => ModuleConfig(
      key: 'x',
      path: 'x',
      title: 'X',
      icon: Icons.abc,
      color: Colors.teal,
      canWrite: canWrite,
      itemTitle: (m, _) => '${m['name']}',
      fields: const [
        FieldDef('name', label: 'Ad', required: true),
        FieldDef('email', label: 'E-posta', type: FieldType.email),
        FieldDef('note', label: 'Not', type: FieldType.multiline),
        FieldDef('kind',
            label: 'Tip', type: FieldType.select, options: ['a', 'b']),
        FieldDef('prob', label: 'Olasılık', type: FieldType.number, max: 100),
        FieldDef('start_at', label: 'Başlangıç', type: FieldType.dateTime),
        FieldDef('due_date',
            label: 'Bitiş', type: FieldType.dateTime, notBefore: 'start_at'),
      ],
    );

Future<List<Map<String, dynamic>>> _pump(WidgetTester tester,
    {Map<String, dynamic>? initial,
    bool canWrite = true,
    bool withDelete = false}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final saved = <Map<String, dynamic>>[];
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: testLocalizationsDelegates,
    locale: testLocale,
    supportedLocales: const [testLocale],
    home: Scaffold(
      body: CrudFormView(
        config: _cfg(canWrite: canWrite),
        initial: initial,
        onSave: (b) async {
          saved.add(b);
          return null;
        },
        onDelete: withDelete ? () async => null : null,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return saved;
}

void main() {
  test('numberFieldError', () {
    expect(numberFieldError(''), isNull);
    expect(numberFieldError('', required: true), isNotNull);
    expect(numberFieldError('12,5'), isNull);
    expect(numberFieldError('150', max: 100), isNotNull);
    expect(numberFieldError('abc'), 'Geçerli bir sayı yaz');
  });

  testWidgets('duzenlemede temizlenen alanlar null gonderilir', (tester) async {
    final saved = await _pump(tester, initial: {
      'name': 'Ali',
      'note': 'eski not',
      'kind': 'a',
      'prob': 40,
    });
    await tester.enterText(find.widgetWithText(TextFormField, 'eski not'), '');
    await tester.enterText(find.widgetWithText(TextFormField, '40'), '');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final b = saved.single;
    expect(b.containsKey('note'), isTrue);
    expect(b['note'], isNull);
    expect(b['email'], isNull); // hic girilmemis, duzenlemede null
    expect(b['kind'], 'a');
    expect(b['prob'], 0); // NOT NULL sayi kolonu
  });

  testWidgets('olusturmada bos alanlar gonderilmez', (tester) async {
    final saved = await _pump(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Ad *'), 'Ayse');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(saved.single.keys, ['name']);
  });

  testWidgets('gecersiz e-posta ve zorunlu alan alan altinda hata verir',
      (tester) async {
    final saved = await _pump(tester);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'E-posta'), 'yanlis');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.text('Bu alan zorunlu'), findsOneWidget);
    expect(find.text('Geçerli bir e-posta yaz'), findsOneWidget);
  });

  testWidgets('yazma yetkisi yoksa Sil ve Kaydet gorunmez', (tester) async {
    await _pump(tester,
        initial: {'name': 'Ali'}, canWrite: false, withDelete: true);
    expect(find.text('Sil'), findsNothing);
    expect(find.text('Kaydet'), findsNothing);
  });

  testWidgets('Sil onay ister', (tester) async {
    await _pump(tester, initial: {'name': 'Ali'}, withDelete: true);
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Kayıt silinsin mi?'), findsOneWidget);
    await tester.tap(find.text('Vazgeç').last);
    await tester.pumpAndSettle();
  });

  testWidgets('bitis baslangictan onceyse alan altinda hata, kayit yok',
      (tester) async {
    final saved = await _pump(tester, initial: {
      'name': 'Gorev',
      'start_at': DateTime(2026, 12, 3, 15).toUtc().toIso8601String(),
      'due_date': DateTime(2026, 12, 3, 14).toUtc().toIso8601String(),
    });
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.text('Bitiş, başlangıçtan önce olamaz'), findsOneWidget);
  });

  testWidgets('UTC gece yarisi saatsiz kayit gun olarak acilir',
      (tester) async {
    final saved = await _pump(tester, initial: {
      'name': 'Gorev',
      'start_at': '2026-12-03T00:00:00Z',
    });
    expect(find.text('03.12.2026'), findsOneWidget);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(saved.single['start_at'],
        DateTime(2026, 12, 3).toUtc().toIso8601String());
  });
}
