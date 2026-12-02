import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/partner_picker.dart';
import 'package:hanio_app/features/payments/presentation/check_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/checks_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:hanio_app/features/payments/presentation/widgets/check_attachments.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Future<void> _pump(WidgetTester tester, Widget page,
    {String initial = '/x'}) async {
  // Test fontu genis: mobil yerlesimin ust sinirina yakin genislik.
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: initial, routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
    GoRoute(
      path: '/home/m/payments',
      builder: (_, __) => const Text('TAHSILATLAR'),
      routes: [
        GoRoute(
            path: 'new',
            builder: (_, s) =>
                Text('FORM ${s.uri.queryParameters['endorse']}')),
        GoRoute(
          path: 'checks',
          builder: (_, __) => const Text('PORTFOY'),
          routes: [
            GoRoute(
                path: ':id',
                builder: (_, s) => Text('SENET ${s.pathParameters['id']}'))
          ],
        ),
        GoRoute(
            path: ':id',
            builder: (_, s) => Text('ODEME ${s.pathParameters['id']}')),
      ],
    ),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _pickPartner(WidgetTester tester, String name) async {
  // Aramali secici: alana dokun, alt panelde ada dokun.
  final field = find.byType(PartnerPickerField).first;
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _body(MockPaymentRepository repo) =>
    repo.calls['create']!.single as Map<String, dynamic>;

void main() {
  group('PaymentFormPage — dagitim ve on doldurma', () {
    testWidgets('auto_allocate ve Idempotency-Key gonderilir', (tester) async {
      final repo = MockPaymentRepository();
      await _pump(tester, PaymentFormPage(repository: repo));
      expect(find.text('Kalanı otomatik dağıt (en eski vade)'), findsOneWidget);
      await _pickPartner(tester, 'Yildiz Yapi');
      expect(repo.calls['openInstallments'], ['c1', 'in', null]);
      await tester.enterText(find.byType(TextField).first, '500');
      await _tapText(tester, 'Kalanı otomatik dağıt (en eski vade)');
      await _tapText(tester, 'Kaydet');

      expect(_body(repo)['auto_allocate'], isFalse);
      expect(repo.lastIdempotencyKey, matches(RegExp(r'^[0-9a-f]{32}$')));
    });

    testWidgets('customerId ile acilinca cari adi ve taksitler dolu gelir',
        (tester) async {
      final repo = MockPaymentRepository()
        ..installments = {
          'c1': [
            {
              'id': 'i1',
              'order_id': 'o1',
              'order_code': 'ORD-0042',
              'seq': 1,
              'due_date': '2026-10-01T00:00:00Z',
              'remaining': 50,
              'currency': 'USD',
            }
          ]
        };
      await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
      expect(find.text('Yildiz Yapi'), findsOneWidget);
      expect(find.textContaining('ORD-0042'), findsOneWidget);
      expect(find.textContaining('50,00 USD'), findsOneWidget);
    });

    testWidgets('orderId ile acilinca tutar siparisin kalani, taksit secili',
        (tester) async {
      final repo = MockPaymentRepository()
        ..orders = {
          'o1': {
            'id': 'o1',
            'customer_id': 'c1',
            'direction': 'sale',
            'currency': 'TRY'
          }
        }
        ..installments = {
          'c1': [
            {
              'id': 'i0',
              'order_id': 'o0',
              'order_code': 'ORD-0001',
              'seq': 1,
              'remaining': 300,
              'currency': 'TRY'
            },
            {
              'id': 'i1',
              'order_id': 'o1',
              'order_code': 'ORD-0042',
              'seq': 1,
              'remaining': 1200,
              'currency': 'TRY'
            },
          ]
        };
      await _pump(tester, PaymentFormPage(repository: repo, orderId: 'o1'));
      await _tapText(tester, 'Kaydet');
      final b = _body(repo);
      expect(b['customer_id'], 'c1');
      expect(b['amount'], 1200);
      expect(b['allocations'], [
        {'installment_id': 'i1', 'amount': 1200.0}
      ]);
    });

    testWidgets('kendi (temsilci) kasasi onsecilir', (tester) async {
      final repo = MockPaymentRepository(accounts: [
        {'id': 'k1', 'name': 'Merkez Kasa', 'type': 'cash'},
        {'id': 'k2', 'name': 'Ali Kasası', 'type': 'cash', 'mine': true},
      ]);
      await _pump(tester, PaymentFormPage(repository: repo));
      await _pickPartner(tester, 'Yildiz Yapi');
      await tester.enterText(find.byType(TextField).first, '100');
      await _tapText(tester, 'Kaydet');
      expect(_body(repo)['target_account_id'], 'k2');
    });
  });

  group('PaymentFormPage — cek/senet', () {
    testWidgets('Cek ve Senet ayri yontemler; Havale API degeri eft',
        (tester) async {
      final repo = MockPaymentRepository();
      await _pump(tester, PaymentFormPage(repository: repo));

      expect(find.text('Çek'), findsOneWidget);
      expect(find.text('Senet'), findsOneWidget);
      expect(find.text('Çek/Senet'), findsNothing);

      await _pickPartner(tester, 'Yildiz Yapi');
      await tester.enterText(find.byType(TextField).first, '500');
      await _tapText(tester, 'Havale/EFT');
      await _tapText(tester, 'Kaydet');

      expect(_body(repo)['method'], 'eft');
      expect(_body(repo)['target_account_id'], 'k1');
    });

    testWidgets('portfoy hesabi kasa seciminde yok; varsayilan ilk kasa',
        (tester) async {
      final repo = MockPaymentRepository(accounts: [
        {'id': 'pf', 'name': 'Çek/Senet Portföyü', 'type': 'check_portfolio'},
        {'id': 'k1', 'name': 'Merkez Kasa', 'type': 'cash'},
      ]);
      await _pump(tester, PaymentFormPage(repository: repo));
      expect(find.text('Çek/Senet Portföyü'), findsNothing);
      expect(find.text('Merkez Kasa'), findsOneWidget);

      await _pickPartner(tester, 'Yildiz Yapi');
      await tester.enterText(find.byType(TextField).first, '100');
      await _tapText(tester, 'Kaydet');
      expect(_body(repo)['target_account_id'], 'k1');
    });

    testWidgets('senet tahsilatinda senede ozgu alanlar ve belgeler alani',
        (tester) async {
      final repo = MockPaymentRepository();
      await _pump(tester, PaymentFormPage(repository: repo));
      await _tapText(tester, 'Senet');

      expect(find.text('Senet no'), findsOneWidget);
      expect(find.text('Borçlu'), findsOneWidget);
      expect(find.text('Kefil (isteğe bağlı)'), findsOneWidget);
      expect(find.text('Banka'), findsNothing);
      expect(find.text('Belgeler (fotoğraf / PDF)'), findsOneWidget);
      // Fatura / belge katlanir "Ek bilgiler" bolumunde.
      await _tapText(tester, 'EK BİLGİLER');
      // Senet belgeleri + her kayittaki fatura/belge alani.
      expect(find.byType(CheckAttachmentsField), findsNWidgets(2));
      expect(find.text('Fatura / belge (isteğe bağlı)'), findsOneWidget);
      expect(find.textContaining('Portföyü hesabına girer'), findsOneWidget);
      expect(find.text('Kasa/Hesap'), findsNothing);
    });

    testWidgets('senet tahsilati vade olmadan kaydedilmez', (tester) async {
      final repo = MockPaymentRepository();
      await _pump(tester, PaymentFormPage(repository: repo));
      await _pickPartner(tester, 'Yildiz Yapi');
      await tester.enterText(find.byType(TextField).first, '15000');
      await _tapText(tester, 'Senet');
      await _tapText(tester, 'Kaydet');

      expect(find.text('Vade tarihi seç'), findsOneWidget);
      expect(repo.countOf('create'), 0);
    });

    testWidgets('senet tahsilati: senet bilgileri gider, kasa gitmez',
        (tester) async {
      final repo = MockPaymentRepository();
      await _pump(tester, PaymentFormPage(repository: repo));
      await _pickPartner(tester, 'Yildiz Yapi');
      await tester.enterText(find.byType(TextField).first, '15000');
      await _tapText(tester, 'Senet');

      Finder field(String label) => find.descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Column))
                .first,
            matching: find.byType(TextField),
          );
      await tester.enterText(field('Senet no'), 'S-1001');
      await tester.enterText(field('Borçlu'), 'Ali Veli');
      await tester.enterText(field('Kefil (isteğe bağlı)'), 'Ayse Kaya');
      await _tapText(tester, 'Seçilmedi');
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Kaydet');

      final b = _body(repo);
      expect(b['method'], 'promissory_note');
      expect(b.containsKey('target_account_id'), isFalse);
      expect(b['check']['check_no'], 'S-1001');
      expect(b['check']['drawer_name'], 'Ali Veli');
      expect(b['check']['guarantor_name'], 'Ayse Kaya');
      expect(b['check']['due_date'], isNotNull);
      expect(b['check'].containsKey('bank_name'), isFalse);
    });

    testWidgets(
        'odemede senet: portfoyden secilir, tutar toplanir, ciro govdesi',
        (tester) async {
      final repo = MockPaymentRepository(checkList: [
        sampleNote('n1', amount: 15000, no: 'S-1001'),
        sampleNote('n2', amount: 8000, no: 'S-1002'),
        sampleNote('n3', amount: 5, days: 0), // vadesi gelmis: listelenmez
      ]);
      await _pump(tester, PaymentFormPage(repository: repo));
      await _tapText(tester, 'Ödeme');
      await _pickPartner(tester, 'Ege Toptan');
      await _tapText(tester, 'Senet');

      expect(repo.calls['checks'], [null, 'promissory_note', true]);
      expect(find.text('S-1001'), findsOneWidget);
      expect(find.text('S-1002'), findsOneWidget);
      expect(find.text('S-n3'), findsNothing);
      expect(find.text('Kasa/Hesap'), findsNothing);

      await _tapText(tester, 'S-1001');
      await _tapText(tester, 'S-1002');
      expect(find.text('2 seçili'), findsOneWidget);
      expect(find.text('23.000,00 TRY'), findsWidgets);

      await _tapText(tester, 'Kaydet');
      final b = _body(repo);
      expect(b['direction'], 'out');
      expect(b['method'], 'promissory_note');
      expect(b['endorse_check_ids'], ['n1', 'n2']);
      expect(b['amount'], 23000);
      expect(b.containsKey('check'), isFalse);
      expect(b.containsKey('currency'), isFalse);
      expect(b.containsKey('target_account_id'), isFalse);
    });

    testWidgets('odemede senet secilmeden kaydedilmez', (tester) async {
      final repo = MockPaymentRepository(checkList: [sampleNote('n1')]);
      await _pump(tester, PaymentFormPage(repository: repo));
      await _tapText(tester, 'Ödeme');
      await _pickPartner(tester, 'Ege Toptan');
      await _tapText(tester, 'Senet');
      await _tapText(tester, 'Kaydet');

      expect(find.text('Portföyden verilecek senet seç'), findsOneWidget);
      expect(repo.countOf('create'), 0);
    });

    testWidgets('portfoy bossa bilgi mesaji', (tester) async {
      final repo = MockPaymentRepository();
      await _pump(tester, PaymentFormPage(repository: repo));
      await _tapText(tester, 'Ödeme');
      await _tapText(tester, 'Çek');
      expect(find.text('Portföyde vadesi gelmemiş çek yok.'), findsOneWidget);
    });

    testWidgets('"Tedarikciye ver" ile acilinca odeme + senet secili gelir',
        (tester) async {
      final repo = MockPaymentRepository(checkList: [
        sampleNote('n1', amount: 15000, no: 'S-1001'),
        sampleNote('n2')
      ]);
      await _pump(
          tester, PaymentFormPage(repository: repo, endorseCheckId: 'n1'));

      expect(repo.calls['checkDetail'], ['n1']);
      expect(find.text('Tedarikçi'), findsOneWidget);
      expect(find.text('1 seçili'), findsOneWidget);
      expect(find.text('15.000,00 TRY'), findsWidgets);
    });
  });

  group('portfoy sayfalari', () {
    testWidgets('liste: toplam, vade uyarisi, satira dokununca detay',
        (tester) async {
      final repo = MockPaymentRepository(checkList: [
        sampleNote('n1', amount: 15000, no: 'S-1001', days: 3, files: 2),
        sampleNote('n2', amount: 8000, no: 'S-1002', days: 40),
      ]);
      await _pump(tester, ChecksPage(repository: repo));

      expect(find.text('23.000,00 TRY'), findsOneWidget);
      expect(find.text('Senet S-1001'), findsOneWidget);
      expect(find.textContaining('3 gün'), findsOneWidget);
      expect(find.text('2'), findsWidgets); // belge sayisi
      await _tapText(tester, 'Senet S-1002');
      expect(find.text('SENET n2'), findsOneWidget);
    });

    testWidgets('detay: bilgiler, belgeler, Tedarikciye ver formu acar',
        (tester) async {
      final repo = MockPaymentRepository(details: {
        'n1': {
          'check': {
            ...sampleNote('n1', no: 'S-1001'),
            'guarantor_name': 'Ayse Kaya'
          },
          'attachments': [
            {
              'id': 'a1',
              'url': 'https://cdn/senet.pdf',
              'file_name': 'senet.pdf',
              'mime_type': 'application/pdf'
            },
          ],
          'payment': {'id': 'p1', 'received_at': '2026-10-01T00:00:00Z'},
        },
      });
      await _pump(tester, CheckDetailPage(id: 'n1', repository: repo));

      expect(find.text('Senet S-1001'), findsOneWidget);
      expect(find.text('Ayse Kaya'), findsOneWidget);
      expect(find.text('BELGELER · 1'), findsOneWidget);
      expect(find.text('senet.pdf'), findsOneWidget);
      expect(find.text('Alındığı tahsilat'), findsOneWidget);

      await _tapText(tester, 'Tedarikçiye ver');
      expect(find.text('FORM n1'), findsOneWidget);
    });

    testWidgets('ciro edilmis senette Tedarikciye ver yok, kime verildigi var',
        (tester) async {
      final repo = MockPaymentRepository(details: {
        'n1': {
          'check': {
            ...sampleNote('n1', status: 'endorsed'),
            'endorsed_to_name': 'Ege Toptan',
            'endorsed_at': '2026-10-12T10:00:00Z'
          },
          'endorsed_payment': {
            'id': 'p9',
            'received_at': '2026-10-12T00:00:00Z'
          },
        },
      });
      await _pump(tester, CheckDetailPage(id: 'n1', repository: repo));

      expect(find.text('Tedarikçiye ver'), findsNothing);
      expect(find.text('Ege Toptan'), findsOneWidget);
      await _tapText(tester, 'Tedarikçiye verildi');
      expect(find.text('ODEME p9'), findsOneWidget);
    });
  });
}
