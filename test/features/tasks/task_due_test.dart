import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/config/module_registry.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/crud/presentation/widgets/crud_form.dart';
import 'package:hanio_app/features/tasks/data/task.dart';

import '../../support/l10n_app.dart';

void main() {
  group('gorev bitis tarihi', () {
    final now = DateTime(2026, 10, 12, 10, 0);

    test('API UTC degeri yerel saate cevrilir', () {
      final d = parseTaskDue('2026-10-09T14:00:00Z')!;
      expect(d.isUtc, isFalse);
      expect(d, DateTime.utc(2026, 10, 9, 14).toLocal());
      expect(parseTaskDue(null), isNull);
      expect(parseTaskDue(''), isNull);
    });

    test('formatTaskDue: bugun/yarin/dun, saatsiz gun, farkli yil', () {
      expect(formatTaskDue(DateTime(2026, 10, 12, 14, 30), now: now),
          'Bugün 14:30');
      expect(formatTaskDue(DateTime(2026, 10, 13), now: now), 'Yarın');
      expect(
          formatTaskDue(DateTime(2026, 10, 11, 9, 5), now: now), 'Dün 09:05');
      expect(formatTaskDue(DateTime(2026, 10, 9, 17), now: now), '9 Eki 17:00');
      expect(formatTaskDue(DateTime(2027, 1, 3), now: now), '3 Oca 2027');
    });

    test('gecikme: saatli gorev saatinde, saatsiz gorev gun bitince', () {
      expect(
          isTaskOverdue(DateTime(2026, 10, 12, 9), 'todo', now: now), isTrue);
      expect(
          isTaskOverdue(DateTime(2026, 10, 12, 11), 'todo', now: now), isFalse);
      expect(isTaskOverdue(DateTime(2026, 10, 12), 'todo', now: now), isFalse);
      expect(isTaskOverdue(DateTime(2026, 10, 11), 'todo', now: now), isTrue);
      expect(isTaskOverdue(DateTime(2026, 10, 11), 'done', now: now), isFalse);
      expect(isTaskOverdue(null, 'todo', now: now), isFalse);
    });
  });

  group('gorev formu: Bitis (gun ve saat)', () {
    Future<List<Map<String, dynamic>>> pumpForm(WidgetTester tester,
        {Map<String, dynamic>? initial}) async {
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
            config: moduleByKey('tasks')!,
            initial: initial,
            onSave: (b) async {
              saved.add(b);
              return null;
            },
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return saved;
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.text('Kaydet').last);
      await tester.pumpAndSettle();
    }

    testWidgets('gun + saat secilir, UTC ISO gonderilir', (tester) async {
      final saved = await pumpForm(tester, initial: {'title': 'Teklif'});
      expect(find.text('Bitiş (gün ve saat)'), findsOneWidget);

      await tester.tap(find.text('Bitiş (gün ve saat)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_okLabel(tester))); // tarih (bugun)
      await tester.pumpAndSettle();
      expect(find.text('Saat (isteğe bağlı)'), findsOneWidget);
      await tester.tap(find.text(_okLabel(tester))); // saat (09:00)
      await tester.pumpAndSettle();

      final n = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      expect(find.text('${two(n.day)}.${two(n.month)}.${n.year} 09:00'),
          findsOneWidget);

      await save(tester);
      final sent = DateTime.parse(saved.single['due_date'] as String);
      expect(sent.isUtc, isTrue);
      expect(sent.toLocal(), DateTime(n.year, n.month, n.day, 9));
    });

    testWidgets('saat atlanirsa gun saatsiz kaydedilir', (tester) async {
      final saved = await pumpForm(tester, initial: {'title': 'Sayim'});
      await tester.tap(find.text('Bitiş (gün ve saat)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_okLabel(tester)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saatsiz'));
      await tester.pumpAndSettle();

      final n = DateTime.now();
      await save(tester);
      expect(DateTime.parse(saved.last['due_date'] as String).toLocal(),
          DateTime(n.year, n.month, n.day));
    });

    testWidgets('Temizle ile bitis kaldirilir (null gonderilir)',
        (tester) async {
      // Kaydet formu kapatir; temizleme ayri formda denenir.
      final saved = await pumpForm(tester,
          initial: {'title': 'X', 'due_date': '2026-10-09T14:00:00Z'});
      await tester.tap(find.byTooltip('Temizle'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Temizle'), findsNothing);
      await save(tester);
      expect(saved.single.containsKey('due_date'), isTrue);
      expect(saved.single['due_date'], isNull);
    });

    testWidgets('oncelik secenekleri Turkce gosterilir, API degeri gonderilir',
        (tester) async {
      final saved =
          await pumpForm(tester, initial: {'title': 'X', 'priority': 'high'});
      expect(find.text('Yüksek'), findsOneWidget);
      expect(find.text('high'), findsNothing);
      await tester.tap(find.text('Yüksek'));
      await tester.pumpAndSettle();
      expect(find.text('Düşük'), findsWidgets);
      await tester.tap(find.text('Düşük').last);
      await tester.pumpAndSettle();
      await save(tester);
      expect(saved.single['priority'], 'low');
    });

    testWidgets('duzenlemede mevcut deger yerel saatle gelir', (tester) async {
      final utc = DateTime(2026, 10, 9, 17).toUtc();
      await pumpForm(tester,
          initial: {'title': 'X', 'due_date': utc.toIso8601String()});
      expect(find.text('09.10.2026 17:00'), findsOneWidget);
    });
  });
}

/// Tarih/saat secicinin onay dugmesi (yerel: Turkce delegelerle "Tamam").
String _okLabel(WidgetTester tester) =>
    MaterialLocalizations.of(tester.element(find.byType(Scaffold).first))
        .okButtonLabel;
