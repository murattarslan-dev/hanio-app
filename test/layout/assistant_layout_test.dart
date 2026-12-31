import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/di/locator.dart';
import 'package:hanio_app/core/shell/app_shell.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/assistant/data/assistant_repository.dart';
import 'package:hanio_app/features/assistant/logic/assistant_cubit.dart';
import 'package:hanio_app/features/assistant/logic/icon_motion.dart';
import 'package:hanio_app/features/assistant/presentation/assistant_page.dart';
import 'package:hanio_app/features/assistant/presentation/widgets/assistant_icon.dart';
import 'package:hanio_app/features/auth/data/auth_repository.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/auth/logic/auth_cubit.dart';
import 'package:hanio_app/features/notifications/logic/unread_badge_cubit.dart';
import 'package:material_ui/material_ui.dart';

import '../features/assistant/support.dart' hide reply;
import '../support/l10n_app.dart';
import 'app_fonts.dart';
import 'fake_api.dart';
import 'fixtures.dart';
import 'layout_matrix.dart';

User _user({bool? assistant}) => User(
    id: 'u1',
    companyId: 'co1',
    email: 'a@ornek.com',
    name: kLongUser,
    role: 'owner',
    assistantEnabled: assistant);

/// Asistan acik sirket + (istenirse) gonderilmis bir mesaj.
class _Host extends StatefulWidget {
  const _Host({this.message});
  final String? message;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final _auth = AuthCubit(sl<AuthRepository>())
    ..onAuthenticated(_user(assistant: true));
  final _chat = AssistantCubit(AssistantRepository(), FakeAudio());

  @override
  void initState() {
    super.initState();
    if (widget.message case final m?) _chat.send(m);
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _auth),
          BlocProvider.value(value: _chat),
        ],
        child: AssistantPage(speechInput: _speech),
      );
}

late FakeSpeech _speech;

FakeApi _api([List<Map<String, dynamic>> cards = const []]) => FakeApi()
    .on('/assistant/status', {'available': true, 'speech_available': true}).on(
        '/assistant/chat',
        {
          'reply': '$kLongProduct için kaydı oluşturdum.',
          'speech': 'Kaydı oluşturdum.',
          'speech_full': 'Kaydı oluşturdum. Ayrıntılar.',
          'cards': cards,
        },
        method: 'POST');

Widget Function() _host([String? message]) => () {
      _speech = FakeSpeech();
      return _Host(message: message);
    };

void main() {
  layoutMatrix('asistan: bos sohbet', _host(),
      api: _api, hub: false, expectText: 'Bugün takvimde ne var?');

  layoutMatrix('asistan: bilgilendirme', _host(),
      hub: false,
      expectText: 'Sohbetlerin kaydedilir',
      api: () => FakeApi().on('/assistant/status', {
            'available': true,
            'speech_available': true,
            'notice': noticeJson(),
          }),
      interact: (tester, c) async {
        // Kabul ucu yok (404): hata satiri da sigmali.
        final ok = find.text('Anladım');
        await tester.ensureVisible(ok);
        await tester.tap(ok);
        await tester.pumpAndSettle();
        expect(find.text('Onayın kaydedilemedi. Tekrar dene.'), findsOneWidget);
      });

  layoutMatrix('asistan: durum okunamadi', _host(),
      hub: false,
      expectText: 'Asistan açılamadı. Tekrar dene.',
      api: () => FakeApi().on('/assistant/status', 'bozuk'));

  Map<String, dynamic> big(Map<String, dynamic> j) => {
        ...j,
        'amount': kBig,
        'grand_total': kBig,
        'balance': kBig,
        'overdue_amount': kBig,
        'customer_balance': kBig,
        'account_name': kLongAccount,
      };
  layoutMatrix('asistan: kartlar',
      _host('$kLongName için $kLongProduct teklifi hazırla'),
      hub: false,
      expectText: 'Sesli oku',
      api: () => _api([
            big(paymentJson(name: kLongName)),
            big(quoteJson(name: kLongName)),
            choiceJson(name: kLongName),
            big(customerJson(name: kLongName)),
            listJson(name: kLongName),
          ]));

  Map<String, dynamic> confirm(Map<String, dynamic> record, String action) => {
        ...confirmJson(action: action, contact: kLongName, record: record),
        'note': kLongProduct,
        'effects': [
          'Taslak açılır, müşteriye gönderilmez. 1 teklif hakkı harcar.'
        ],
      };
  layoutMatrix('asistan: geri acilan sohbet ve onay', _host(),
      hub: false,
      expectText: 'Onayla',
      api: () => FakeApi().on('/assistant/status', {
            'available': true,
            'speech_available': true,
            'notice': noticeJson(accepted: true),
          }).on('/assistant/conversation', {
            'ended': false,
            'expires_in': null,
            'conversation': savedJson([
              savedMessage('m1', '$kLongName için tahsilat', cards: [
                confirm(big(paymentJson(name: kLongName)), 'payment_cancel')
                  ..['status'] = 'superseded'
                  ..['id'] = 'k0',
              ]),
              savedMessage('m2', '$kLongProduct teklifi',
                  awaiting: 'confirm',
                  cards: [confirm(big(quoteJson(name: kLongName)), 'quote')]),
            ], more: true),
          }),
      interact: (tester, c) async {
        // Dar ekranda "+" kabugun bandindadir (burada kabuk yok).
        if (find.byTooltip('Yeni sohbet').evaluate().isEmpty) return;
        await tester.tap(find.byTooltip('Yeni sohbet').first);
        await tester.pumpAndSettle();
        expect(find.text('Sohbete dön'), findsOneWidget);
        await tester.tap(find.text('Sohbete dön'));
        await tester.pumpAndSettle();
      });

  layoutMatrix('asistan: yaniti bildir', _host('Borcu ne kadar'),
      hub: false,
      api: _api,
      expectText: 'Yanıtı bildir', interact: (tester, c) async {
    await tester.ensureVisible(find.text('Yanıtı bildir'));
    await tester.tap(find.text('Yanıtı bildir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uygunsuz ya da rahatsız edici'));
    await tester.enterText(find.byType(TextField).last, kLongProduct);
    // Uc yok (404): hata satiri da sigmali.
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();
    expect(find.text('Bu yanıt şu an bildirilemiyor. Daha sonra tekrar dene.'),
        findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
  });

  layoutMatrix('asistan: hata', _host('Tahsilat gir'),
      hub: false,
      expectText: 'Tekrar dene',
      api: () => FakeApi().on('/assistant/status',
          {'available': false, 'speech_available': false}));

  layoutMatrix('asistan: dinleme', _host(), hub: false, api: _api,
      interact: (tester, c) async {
    await tester.tap(find.byTooltip('Sesle söyle'));
    await tester.pump();
    _speech.onText('$kLongName firmasından beş bin lira nakit tahsilat gir');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Dinliyorum'), findsOneWidget);
    _speech.onEnd();
  });

  group('golden', () {
    setUp(loadAppFonts);

    for (final dark in [false, true]) {
      // Yazi tipi yuklenmeden (setUp) tema kurulmasin.
      ThemeData theme() => dark ? AppTheme.dark() : AppTheme.light();
      final name = dark ? 'dark' : 'light';

      // Sohbet ekrani: sunucudan geri acilan sohbet, bekleyen onay ve "+" uyarisi.
      Future<void> chat(
          WidgetTester tester, List<Map<String, dynamic>> messages) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final api = await setupFakeApi();
        api.notice = noticeJson(accepted: true);
        api.speechAvailable = false;
        api.saved = savedJson(messages);
        final auth = AuthCubit(AuthRepository(sl(), sl()))
          ..onAuthenticated(_user(assistant: true));
        final cubit = AssistantCubit(AssistantRepository(), FakeAudio());
        final router = GoRouter(initialLocation: '/home/assistant', routes: [
          ShellRoute(
              builder: (_, __, child) => AppShell(child: child),
              routes: [
                GoRoute(
                    path: '/home/assistant',
                    builder: (_, __) =>
                        AssistantPage(speechInput: FakeSpeech())),
              ]),
        ]);
        addTearDown(router.dispose);
        await tester.pumpWidget(MultiBlocProvider(
          providers: [
            BlocProvider.value(value: auth),
            BlocProvider.value(value: cubit),
            BlocProvider(create: (_) => UnreadBadgeCubit()),
          ],
          child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: theme(),
              builder: (context, child) =>
                  ColoredBox(color: context.palette.background, child: child),
              routerConfig: router,
              locale: testLocale,
              supportedLocales: const [testLocale],
              localizationsDelegates: testLocalizationsDelegates),
        ));
        await tester.pumpAndSettle();
      }

      Future<void> golden(String file) => expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/assistant_$file-$name.png'));

      final pending = [
        savedMessage('m1', '1000 lira para tahsil ettim',
            reply: 'Kimden ve hangi yöntemle aldın?', awaiting: 'question'),
        savedMessage('m2', 'Nakit murattan aldım',
            reply: 'Özet', awaiting: 'confirm', cards: [confirmJson()]),
      ];
      testWidgets('onay karti ($name)', (tester) async {
        await chat(tester, pending);
        await golden('confirm');
      });
      testWidgets('yarim is uyarisi ($name)', (tester) async {
        await chat(tester, pending);
        await tester.tap(find.byTooltip('Yeni sohbet'));
        await tester.pumpAndSettle();
        await golden('unfinished');
      });
      testWidgets('yaniti bildir ($name)', (tester) async {
        await chat(tester, [
          savedMessage('m1', 'Demir Yapı’nın geciken borcu ne kadar?',
              reply: 'Demir Yapı’nın vadesi geçen borcu 12.000,00 TRY.'),
        ]);
        await tester.tap(find.text('Yanıtı bildir'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yanlış bilgi'));
        await tester.pumpAndSettle();
        await golden('report');
      });
      testWidgets('geri acilan sohbet ($name)', (tester) async {
        await chat(tester, [
          savedMessage('m2', 'Nakit murattan aldım',
              cards: [confirmJson(status: 'done')]),
          savedMessage('m3', 'Onayla',
              reply: 'Tahsilat kaydedildi: Marsoft, 1.000,00 TRY.',
              cards: [
                {
                  ...paymentJson(name: 'Marsoft', canCancel: false),
                  'amount': 1000,
                  'status': 'cancelled'
                }
              ]),
        ]);
        await golden('restored');
      });

      // Her durum: 24, 48, 128 px zeminde + 48 px teal serit uzerinde.
      for (final mood in AssistantMood.values) {
        testWidgets('ikon ${mood.name} ($name)', (tester) async {
          tester.view.physicalSize = const Size(400, 200);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(testApp(
              Builder(
                builder: (context) => RepaintBoundary(
                  key: const ValueKey('golden'),
                  child: ColoredBox(
                    color: context.palette.background,
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (final s in const [24.0, 48.0, 128.0])
                            AssistantIcon(mood: mood, size: s, frozenAt: .4),
                          ColoredBox(
                              color: context.palette.primary,
                              child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: AssistantIcon(
                                      mood: mood, onBand: true, frozenAt: .4))),
                        ]),
                  ),
                ),
              ),
              theme: theme()));
          await expectLater(
              find.byKey(const ValueKey('golden')),
              matchesGoldenFile(
                  'goldens/assistant_icon_${mood.name}-$name.png'));
        });
      }

      // Kapali: bu ozellikten onceki hub ile piksel piksel ayni olmali.
      for (final on in [false, true]) {
        testWidgets('hub asistan ${on ? 'acik' : 'kapali'} ($name)',
            (tester) async {
          tester.view.physicalSize = const Size(360, 300);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final api = await setupFakeApi();
          expect(api.requests, isEmpty);
          final router = GoRouter(initialLocation: '/home', routes: [
            ShellRoute(
                builder: (_, __, child) => AppShell(child: child),
                routes: [
                  GoRoute(
                      path: '/home',
                      builder: (context, _) =>
                          ColoredBox(color: context.palette.background)),
                ]),
          ]);
          addTearDown(router.dispose);
          await tester.pumpWidget(MultiBlocProvider(
            providers: [
              BlocProvider(
                  create: (_) => AuthCubit(AuthRepository(sl(), sl()))
                    ..onAuthenticated(_user(assistant: on))),
              BlocProvider(create: (_) => UnreadBadgeCubit()),
            ],
            child: MediaQuery.fromView(
              view: tester.view,
              child: MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  theme: theme(),
                  routerConfig: router,
                  locale: testLocale,
                  supportedLocales: const [testLocale],
                  localizationsDelegates: testLocalizationsDelegates),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 100));
          await expectLater(
              find.byType(AppShell),
              matchesGoldenFile(
                  'goldens/shell_hub_${on ? 'assistant' : 'default'}-$name.png'));
        });
      }
    }
  });
}
