import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/calendar/data/calendar_event.dart';
import 'package:hanio_app/features/calendar/data/calendar_repository.dart';
import 'package:hanio_app/features/calendar/logic/calendar_cubit.dart';
import 'package:hanio_app/features/calendar/presentation/calendar_page.dart';
import 'package:hanio_app/features/calendar/presentation/widgets/calendar_week_card.dart';
import '../../support/l10n_app.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

final _today = DateTime(2026, 10, 12);

Map<String, dynamic> _ev(String date, String type, String title,
        {num? amount,
        String cur = 'TRY',
        num? rate,
        String status = '',
        bool overdue = false,
        String? time,
        String ref = 'order'}) =>
    {
      'date': date,
      'type': type,
      'title': title,
      'subtitle': 'alt',
      if (time != null) 'time': time,
      if (amount != null) 'amount': amount,
      'currency': cur,
      if (amount != null) 'amount_try': amount * (rate ?? 1),
      'status': status,
      'overdue': overdue,
      'ref_type': ref,
      'ref_id': 'r-$title',
    };

class _Repo implements CalendarRepository {
  _Repo([List<Map<String, dynamic>>? events, this.overdue = const {}])
      : events = events ?? _sample;
  final List<Map<String, dynamic>> events;
  final Map<String, dynamic> overdue;
  final calls = <(DateTime, DateTime)>[];
  bool fail = false;

  @override
  Future<CalendarData> range(DateTime from, DateTime to) async {
    calls.add((from, to));
    if (fail) throw Exception('x');
    return CalendarData.fromJson({
      'events': events.where((e) {
        final d = DateTime.parse(e['date'] as String);
        return !d.isBefore(from) && !d.isAfter(to);
      }).toList(),
      'overdue': overdue,
      'withdrawable': 0,
    });
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

final _sample = [
  _ev('2026-10-10', 'receivable', 'Kaya Insaat', amount: 12250, overdue: true),
  _ev('2026-10-12', 'visit', 'Akin Mobilya', time: '14:30', ref: 'visit'),
  _ev('2026-10-12', 'task', 'Depo sayimi', status: 'in_progress', ref: 'task'),
  _ev('2026-10-15', 'receivable', 'Yildiz Yapi', amount: 12000),
  _ev('2026-10-15', 'pos', 'Akin Mobilya', amount: 15750, ref: 'cash_account'),
  _ev('2026-10-15', 'payable', 'Demir Hirdavat', amount: 7800),
  _ev('2026-10-21', 'receivable', 'Ege Toptan',
      amount: 100, cur: 'USD', rate: 40),
  _ev('2026-10-19', 'check', 'Yildiz Yapi', amount: 22500, ref: 'check'),
  _ev('2026-10-12', 'unknown_type', 'Yeni tur'),
];

void main() {
  test('tahmin olayi: etiketlenir, gun toplamina girmez', () {
    final f = CalendarEvent.fromJson({
      'date': '2026-11-05',
      'type': 'forecast',
      'title': 'Kira',
      'amount': 30000,
      'amount_try': 30000,
      'status': 'out',
      'ref_type': 'forecast',
      'forecast': {
        'date': '2026-11-05',
        'key': 'cat:out:kira',
        'label': 'Kira',
        'direction': 'out',
        'kind': 'expense',
        'amount': 30000,
      },
    })!;
    final r = CalendarEvent.fromJson({
      'date': '2026-11-05',
      'type': 'payable',
      'title': 'Ege',
      'amount': 1000,
      'amount_try': 1000,
    })!;
    expect(f.type, CalendarEventType.forecast);
    expect(f.statusLabel, 'Tahmin');
    expect(f.type.isMoney, isFalse);
    expect(moneyTotals([f, r]), (0.0, 1000.0));
    // Dokununca kaydet / gizle sayfasi icin tahmin satiri tasinir.
    expect(f.forecast?['key'], 'cat:out:kira');
    expect(r.forecast, isNull);
  });

  group('monthGrid', () {
    test('pazartesiden pazara tam haftalar', () {
      final (s, e) = monthGrid(DateTime(2026, 10));
      expect(s, DateTime(2026, 9, 28));
      expect(e, DateTime(2026, 11, 1));
      expect(s.weekday, DateTime.monday);
      expect(e.weekday, DateTime.sunday);
      expect((e.difference(s).inDays + 1) % 7, 0);
      // API siniri (62 gun) asilmaz.
      for (var m = 1; m <= 12; m++) {
        final (a, b) = monthGrid(DateTime(2026, m));
        expect(b.difference(a).inDays + 1, lessThanOrEqualTo(42));
      }
    });
  });

  test('moneyTotals: giris/cikis TRY, ziyaret/gorev sayilmaz', () {
    final data = CalendarData.fromJson({'events': _sample});
    final (inc, out) = moneyTotals(data.events);
    expect(inc, 12250 + 12000 + 15750 + 4000 + 22500);
    expect(out, 7800);
    // Bilinmeyen tur atlanir.
    expect(data.events.any((e) => e.title == 'Yeni tur'), isFalse);
  });

  group('CalendarCubit', () {
    test('ay izgarasini yukler, gun secer, ay degistirir', () async {
      final repo = _Repo();
      final c = CalendarCubit(repo, today: _today);
      await _settle();
      expect(c.state.status, CalendarStatus.loaded);
      expect(repo.calls.single, (DateTime(2026, 9, 28), DateTime(2026, 11, 1)));
      expect(c.state.selectedEvents.map((e) => e.type),
          [CalendarEventType.visit, CalendarEventType.task]);

      await c.select(DateTime(2026, 10, 15));
      expect(c.state.selectedEvents, hasLength(3));
      expect(repo.calls, hasLength(1)); // ayni ay: yeniden yuklemez

      await c.shiftMonth(1);
      expect(c.state.month, DateTime(2026, 11));
      expect(c.state.selected, DateTime(2026, 11, 15));
      expect(repo.calls.last, (DateTime(2026, 10, 26), DateTime(2026, 12, 6)));

      await c.goToday(_today);
      expect(c.state.month, DateTime(2026, 10));
      expect(c.state.selected, _today);
      await c.close();
    });

    test('31 Ocak -> Subat secili gun ayin son gunune kayar', () async {
      final c =
          CalendarCubit(_Repo(const []), initialDay: DateTime(2026, 1, 31));
      await _settle();
      await c.shiftMonth(1);
      expect(c.state.selected, DateTime(2026, 2, 28));
      await c.close();
    });

    test('tur filtresi', () async {
      final c = CalendarCubit(_Repo(), today: _today);
      await _settle();
      c.toggleType(CalendarEventType.task);
      expect(c.state.selectedEvents.single.type, CalendarEventType.visit);
      c.toggleType(CalendarEventType.task);
      expect(c.state.selectedEvents, hasLength(2));
      await c.close();
    });

    test('hata', () async {
      final c = CalendarCubit(_Repo()..fail = true, today: _today);
      await _settle();
      expect(c.state.status, CalendarStatus.error);
      await c.close();
    });
  });

  Future<GoRouter> pump(WidgetTester tester, Widget page,
      {Size size = const Size(412, 1600)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: '/x', routes: [
      GoRoute(path: '/x', builder: (_, __) => page),
      GoRoute(
          path: '/home/calendar',
          builder: (_, s) =>
              Text('TAKVIM ${s.uri.queryParameters['d'] ?? ''}')),
      GoRoute(
        path: '/home/m/orders/:id',
        builder: (_, s) => Text('SIPARIS ${s.pathParameters['id']}'),
      ),
    ]);
    await tester.pumpWidget(MaterialApp.router(
        localizationsDelegates: testLocalizationsDelegates,
        locale: testLocale,
        supportedLocales: const [testLocale],
        theme: AppTheme.light(),
        routerConfig: router));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets(
      'takvim: gun detayi, toplamlar, gecikenler; olaya dokununca kayda gider',
      (tester) async {
    await pump(
        tester,
        CalendarPage(
            repository: _Repo(
                null, {'receivable': 12250, 'installments': 1, 'tasks': 1}),
            today: _today));

    expect(find.text('Ekim 2026'), findsOneWidget);
    expect(find.text('12 Ekim Pazartesi · Bugün'), findsOneWidget);
    expect(find.text('Akin Mobilya'), findsOneWidget);
    expect(find.text('Devam ediyor'), findsOneWidget);
    expect(
        find.textContaining(
            'Gecikmiş: tahsil edilmemiş 12.250,00 TRY · 1 görev'),
        findsOneWidget);

    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    expect(find.text('15 Ekim Perşembe'), findsOneWidget);
    expect(find.textContaining('Beklenen giriş 27.750,00'), findsOneWidget);
    expect(find.textContaining('Ödenecek 7.800,00'), findsWidgets);
    expect(find.text('− 7.800,00 TRY'), findsOneWidget);

    await tester.tap(find.text('Demir Hirdavat'));
    await tester.pumpAndSettle();
    expect(find.text('SIPARIS r-Demir Hirdavat'), findsOneWidget);
  });

  testWidgets('gun programi: saatli ziyaret/gorev araligiyla cizelgede',
      (tester) async {
    final events = [
      {
        ..._ev('2026-10-12', 'visit', 'Klinik A', time: '10:00', ref: 'visit'),
        'end_time': '11:30'
      },
      {
        ..._ev('2026-10-12', 'task', 'Stand kurulumu',
            time: '15:00', ref: 'task'),
        'end_time': '10:00',
        'end_date': '2026-10-13'
      },
      _ev('2026-10-12', 'receivable', 'Kaya Insaat', amount: 500),
    ];
    await pump(tester, CalendarPage(repository: _Repo(events), today: _today));

    expect(find.text('Gün programı'), findsOneWidget);
    expect(find.byKey(const ValueKey('day-timeline')), findsOneWidget);
    // Liste satirinda aralik; ertesi gune tasan bitis gunuyle.
    expect(find.textContaining('10:00–11:30'), findsWidgets);
    expect(find.textContaining('15:00 – 13.10.2026 10:00'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Saatli olay yoksa cizelge cizilmez.
    await pump(
        tester,
        CalendarPage(
            repository:
                _Repo([_ev('2026-10-12', 'receivable', 'X', amount: 1)]),
            today: _today));
    expect(find.byKey(const ValueKey('day-timeline')), findsNothing);
  });

  testWidgets('takvim dar ekranda ve genis ekranda tasmaz', (tester) async {
    await pump(tester, CalendarPage(repository: _Repo(), today: _today),
        size: const Size(340, 1600));
    expect(tester.takeException(), isNull);
    await pump(tester, CalendarPage(repository: _Repo(), today: _today),
        size: const Size(1280, 900));
    expect(tester.takeException(), isNull);
  });

  testWidgets('anasayfa karti: ListView icinde render olur, ozet ve gune git',
      (tester) async {
    final router = await pump(
      tester,
      Scaffold(
        body: ListView(children: [
          CalendarWeekCard(
              repository: _Repo(null, {'installments': 1}), today: _today),
        ]),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('ÖNÜMÜZDEKİ 7 GÜN'), findsOneWidget);
    expect(find.textContaining('Giriş 27.750,00'), findsOneWidget);
    expect(find.textContaining('Ödenecek 7.800,00'), findsOneWidget);
    expect(find.text('1 ziyaret'), findsOneWidget);
    expect(find.text('1 görev'), findsOneWidget);
    expect(find.text('Gecikmiş: 1 taksit'), findsOneWidget);

    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    expect(find.text('TAKVIM 2026-10-15'), findsOneWidget);
    expect(router.state.uri.toString(), '/home/calendar?d=2026-10-15');
  });
}
