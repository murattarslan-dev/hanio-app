import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/visits/data/visit_repository.dart';
import 'package:hanio_app/features/visits/presentation/widgets/visit_form_dialog.dart';

import '../../support/l10n_app.dart';

/// Bellek ici [VisitRepository]: create govdesini kaydeder.
class _MockVisitRepository implements VisitRepository {
  final created = <Map<String, dynamic>>[];
  bool fail = false;

  @override
  Future<void> create(Map<String, dynamic> body) async {
    if (fail) throw Exception('kayit hatasi');
    created.add(body);
  }

  @override
  Future<List<Map<String, dynamic>>> searchPartners(String q) async => [
        {'id': 'c1', 'name': 'Yildiz Yapi'},
        {'id': 'c2', 'name': 'Kaya Insaat'},
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Dialogu bir dugmeyle acar; sonuc [result]'a yazilir.
Future<void> _open(WidgetTester tester, _MockVisitRepository repo,
    void Function(bool?) onResult) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(testApp(Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () async => onResult(await showDialog<bool>(
              context: context,
              builder: (_) => VisitFormDialog(repository: repo))),
          child: const Text('AC'),
        ),
      ),
    ),
  )));
  await tester.tap(find.text('AC'));
  await tester.pumpAndSettle();
}

Future<void> _pickCustomer(WidgetTester tester) async {
  await tester.tap(find.text('Müşteri ara ve seç'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Yildiz Yapi'));
  await tester.pumpAndSettle();
}

/// Saat secici: metin girisine gecip saati yazar ([hour] null = varsayilan).
Future<void> _pickTime(WidgetTester tester, String label, {int? hour}) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
  if (hour != null) {
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.descendant(
        of: find.byType(TimePickerDialog), matching: find.byType(TextField));
    await tester.enterText(fields.first, '$hour');
    await tester.enterText(fields.last, '00');
    await tester.pump();
  }
  await tester.tap(find.text('Tamam'));
  await tester.pumpAndSettle();
}

Future<void> _choosePlanned(WidgetTester tester) async {
  await tester.tap(find.text('Planlı'));
  await tester.pumpAndSettle();
}

Future<void> _pickToday(WidgetTester tester) async {
  await tester.tap(find.text('Planlanan tarih *'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tamam'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('plansiz ziyaret: musteri zorunlu, secilince kaydeder',
      (tester) async {
    final repo = _MockVisitRepository();
    bool? result;
    await _open(tester, repo, (r) => result = r);
    expect(find.text('Yeni ziyaret'), findsOneWidget);
    // Plansizda tarih/saat alani yok.
    expect(find.text('Planlanan tarih *'), findsNothing);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Müşteri seç'), findsOneWidget);
    expect(repo.created, isEmpty);

    await _pickCustomer(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'Amaç'), '  Numune teslimi ');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    final body = repo.created.single;
    expect(body['type'], 'unplanned');
    expect(body['customer_id'], 'c1');
    expect(body['purpose'], 'Numune teslimi');
    expect(body.containsKey('planned_at'), isFalse);
  });

  testWidgets('planli ziyaret: tarih zorunlu, saatsiz gun olarak gider',
      (tester) async {
    final repo = _MockVisitRepository();
    await _open(tester, repo, (_) {});
    await _choosePlanned(tester);
    expect(find.text('Başlangıç saati'), findsOneWidget);
    expect(find.text('Bitiş saati'), findsOneWidget);
    await _pickCustomer(tester);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Planlı ziyaret için tarih seç'), findsOneWidget);
    expect(repo.created, isEmpty);

    await _pickToday(tester);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final body = repo.created.single;
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(body['type'], 'planned');
    expect(body['planned_at'],
        '${now.year}-${two(now.month)}-${two(now.day)}T00:00:00Z');
    expect(body.containsKey('planned_end_at'), isFalse);
  });

  testWidgets('bitis saati baslangicsiz secilemez', (tester) async {
    final repo = _MockVisitRepository();
    await _open(tester, repo, (_) {});
    await _choosePlanned(tester);
    await _pickCustomer(tester);
    await _pickToday(tester);
    await _pickTime(tester, 'Bitiş saati');

    expect(find.byKey(const ValueKey('visit-time-error')), findsOneWidget);
    expect(find.text('Bitiş için önce başlangıç saatini seç'), findsOneWidget);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.created, isEmpty);
  });

  testWidgets('bitis baslangictan once olamaz; duzeltilince kaydeder',
      (tester) async {
    final repo = _MockVisitRepository();
    await _open(tester, repo, (_) {});
    await _choosePlanned(tester);
    await _pickCustomer(tester);
    await _pickToday(tester);
    await _pickTime(tester, 'Başlangıç saati', hour: 14);
    await _pickTime(tester, 'Bitiş saati', hour: 10);

    expect(find.text('14:00'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('Bitiş saati başlangıçtan sonra olmalı'), findsOneWidget);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.created, isEmpty);

    // Bitisi temizleyip sonraki bir saat sec.
    await tester.tap(find.byTooltip('Saati temizle').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('visit-time-error')), findsNothing);
    await _pickTime(tester, 'Bitiş saati', hour: 16);
    expect(find.byKey(const ValueKey('visit-time-error')), findsNothing);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final body = repo.created.single;
    final now = DateTime.now();
    final start = DateTime.parse(body['planned_at'] as String).toLocal();
    final end = DateTime.parse(body['planned_end_at'] as String).toLocal();
    expect(
        [start.year, start.month, start.day], [now.year, now.month, now.day]);
    expect(start.hour, 14);
    expect(end.hour, 16);
  });

  testWidgets('kayit hatasi dialogda gosterilir, dialog kapanmaz',
      (tester) async {
    final repo = _MockVisitRepository()..fail = true;
    bool? result;
    await _open(tester, repo, (r) => result = r);
    await _pickCustomer(tester);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Yeni ziyaret'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('degisiklik varken Vazgec onay ister', (tester) async {
    final repo = _MockVisitRepository();
    bool? result;
    await _open(tester, repo, (r) => result = r);
    await _pickCustomer(tester);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    // Onay penceresi acik; dialog hala duruyor.
    expect(result, isNull);
    expect(find.byType(AlertDialog), findsNWidgets(2));
  });
}
