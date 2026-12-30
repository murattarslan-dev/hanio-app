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
