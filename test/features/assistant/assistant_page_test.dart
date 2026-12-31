import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/di/locator.dart';
import 'package:hanio_app/core/shell/app_shell.dart';
import 'package:hanio_app/features/assistant/assistant_module.dart';
import 'package:hanio_app/features/assistant/data/assistant_repository.dart';
import 'package:hanio_app/features/assistant/data/speech_input.dart';
import 'package:hanio_app/features/assistant/logic/assistant_cubit.dart';
import 'package:hanio_app/features/assistant/logic/icon_motion.dart';
import 'package:hanio_app/features/assistant/presentation/assistant_page.dart';
import 'package:hanio_app/features/auth/data/auth_repository.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/auth/logic/auth_cubit.dart';
import 'package:hanio_app/features/notifications/logic/unread_badge_cubit.dart';
import 'package:hanio_app/features/payments/payments_module.dart';
import 'package:hanio_app/features/visits/visits_module.dart';
import 'package:hanio_app/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../../layout/app_fonts.dart';
import '../../support/l10n_app.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'support.dart';

const _chat = '/assistant/chat';

void main() {
  late FakeAssistantApi api;
  late FakeAudio audio;
  late FakeSpeech speech;
  late AssistantCubit cubit;
  late GoRouter router;

  setUp(loadAppFonts);

  Future<void> pump(WidgetTester tester,
      {bool? enabled = true,
      bool mic = true,
      String at = AssistantRoutes.chat,
      Map<String, dynamic>? notice,
      void Function(FakeAssistantApi api)? prepare,
      Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = await setupFakeApi();
    api.notice = notice;
    prepare?.call(api);
    audio = FakeAudio();
    speech = FakeSpeech(isSupported: mic);
    var n = 0;
    cubit =
        AssistantCubit(AssistantRepository(), audio, newId: () => 'id-${++n}')
          ..bindUser('co1/u1');
    final auth = AuthCubit(AuthRepository(sl(), sl()))
      ..onAuthenticated(User(
          id: 'u1',
          companyId: 'co1',
          email: 'm@ornek.com',
          name: 'Murat Arslan',
          role: 'owner',
          assistantEnabled: enabled));
    router = GoRouter(initialLocation: at, routes: [
      ShellRoute(
        builder: (_, __, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('ana sayfa')),
            routes: [
              GoRoute(
                  path: 'assistant',
                  builder: (_, __) => AssistantPage(speechInput: speech)),
              ...paymentRoutes(),
              ...visitRoutes(),
            ],
          ),
        ],
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider.value(value: auth),
        BlocProvider(create: (_) => UnreadBadgeCubit()),
        BlocProvider.value(value: cubit),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
        locale: testLocale,
        supportedLocales: const [testLocale],
        localizationsDelegates: testLocalizationsDelegates,
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// Bosta ikon varken de pumpAndSettle biter; dusunen / konusan ikon ve
  /// ilerleme gostergesi surerken sinirli kare.
  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> say(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-send')));
    await frames(tester);
  }

  final l = lookupAppLocalizations(const Locale('tr'));

  group('hub', () {
    testWidgets('acik: yalniz iki dugme, asistana gider', (tester) async {
      await pump(tester, at: '/home');
      expect(find.byKey(const ValueKey('hub-assistant')), findsOneWidget);
      expect(find.byKey(const ValueKey('hub-menu')), findsOneWidget);
      expect(find.text(l.coreShellHome), findsNothing);
      expect(find.bySemanticsLabel(l.assistantTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hub-assistant')));
      await tester.pumpAndSettle();
      expect(find.byType(AssistantPage), findsOneWidget);
      // Sohbet ekraninda hub yok.
      expect(find.byKey(const ValueKey('hub-menu')), findsNothing);
      expect(router.state.uri.path, AssistantRoutes.chat);
    });

    testWidgets('menu acilir ve icinde Anasayfa var', (tester) async {
      await pump(tester, at: '/home');
      await tester.tap(find.byKey(const ValueKey('hub-menu')));
      await tester.pumpAndSettle();
      expect(find.text(l.coreShellHome), findsOneWidget);
    });

    for (final flag in [false, null]) {
      testWidgets('bayrak $flag: eski hub', (tester) async {
        await pump(tester, enabled: flag, at: '/home');
        expect(find.byType(AssistantIcon), findsNothing);
        expect(find.text(l.coreShellHome), findsOneWidget);
        expect(find.byIcon(Icons.home_outlined), findsOneWidget);
        await tester.tap(find.byIcon(Icons.grid_view_rounded));
        await tester.pumpAndSettle();
        expect(find.text(l.coreShellModules.toUpperCase()), findsOneWidget);
      });
    }

    testWidgets('genis ekran: ust bantta yalniz acikken', (tester) async {
      await pump(tester, at: '/home', size: const Size(1280, 800));
      await tester.tap(find.byKey(const ValueKey('band-assistant')));
      await tester.pumpAndSettle();
      expect(find.byType(AssistantPage), findsOneWidget);
      await pump(tester,
          at: '/home', enabled: false, size: const Size(1280, 800));
      expect(find.byKey(const ValueKey('band-assistant')), findsNothing);
    });
  });

  testWidgets('bayrak kapaliyken adresle gelinse de sohbet acilmaz',
      (tester) async {
    await pump(tester, enabled: false);
    expect(find.text(l.assistantDisabledTitle), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(api.requests, isEmpty);
  });

  testWidgets('bos sohbet: ornek yalniz alana yazilir', (tester) async {
    await pump(tester);
    expect(find.text('Ne yapalım, Murat?'), findsOneWidget);
    expect(find.byTooltip(l.assistantNewChat), findsNothing);
    await tester.tap(find.text(l.assistantExampleDayTitle));
    await tester.pumpAndSettle();
    expect(
        find.widgetWithText(TextField, l.assistantExampleDay), findsOneWidget);
    expect(api.bodies(_chat), isEmpty);
  });

  testWidgets('dugme bosken mikrofon, metin varken gonder; cift dokunma',
      (tester) async {
    await pump(tester);
    expect(find.byTooltip(l.assistantMic), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Tahsilat gir');
    await tester.pump();
    expect(find.byTooltip(l.assistantSend), findsOneWidget);
    api.chat.add((_) => reply(text: 'Girdim.'));
    final button = find.byKey(const ValueKey('assistant-send'));
    await tester.tap(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(api.bodies(_chat), hasLength(1));
    expect(find.text('Girdim.'), findsOneWidget);
    expect(find.byTooltip(l.assistantNewChat), findsOneWidget);
    await tester.tap(find.byTooltip(l.assistantNewChat));
    await tester.pumpAndSettle();
    expect(find.text('Ne yapalım, Murat?'), findsOneWidget);
  });

  testWidgets('klavyeden Enter gonderir', (tester) async {
    await pump(tester);
    api.chat.add((_) => reply(text: 'Girdim.'));
    await tester.enterText(find.byType(TextField), 'Merhaba');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(api.bodies(_chat), hasLength(1));
  });

  testWidgets('hata: neden + ayni istekle tekrar dene', (tester) async {
    await pump(tester);
    api.chat
      ..add(offline)
      ..add((_) => reply(text: 'Girdim.'));
    await say(tester, 'Tahsilat gir');
    expect(find.text(l.assistantErrorNetwork), findsOneWidget);
    await tester.tap(find.text(l.commonRetry));
    await tester.pumpAndSettle();
    expect(find.text('Girdim.'), findsOneWidget);
    final b = api.bodies(_chat);
    expect(b[0]['request_id'], b[1]['request_id']);
  });

  testWidgets('yarida kesilen istek: tekrar yok, islem gecmisi var',
      (tester) async {
    await pump(tester);
    api.chat.add((_) => apiFail(409, 'request_interrupted'));
    await say(tester, 'Tahsilat gir');
    expect(find.text(l.assistantErrorInterrupted), findsOneWidget);
    expect(find.text(l.commonRetry), findsNothing);
    expect(find.text(l.assistantOpenActivity), findsOneWidget);
  });

  testWidgets('tahsilat karti: geri al onaylanir, iptal gorunur',
      (tester) async {
    await pump(tester);
    api.chat.add((_) => reply(text: 'Girdim.', cards: [paymentJson()]));
    api.other['POST /payments/p1/cancel'] = (_) => ok({'id': 'p1'});
    await say(tester, 'Tahsilat gir');
    expect(find.text('Tahsilat · THS-0148'), findsOneWidget);
    expect(find.text('5.000,00 TRY'), findsOneWidget);
    expect(find.text('12.500,00 TRY'), findsOneWidget);
    await tester.tap(find.text(l.commonUndo));
    await tester.pumpAndSettle();
    expect(api.requests.where((r) => r.path.endsWith('/cancel')), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, l.commonUndo));
    await tester.pumpAndSettle();
    expect(find.text(l.assistantStatusCancelled), findsOneWidget);
    expect(find.text(l.commonUndo), findsNothing);
    expect(find.text('12.500,00 TRY'), findsNothing);
  });

  testWidgets('can_cancel yoksa "Geri al" yok', (tester) async {
    await pump(tester);
    api.chat.add((_) => reply(cards: [paymentJson(canCancel: false)]));
    await say(tester, 'x');
    expect(find.text(l.assistantOpenRecord), findsOneWidget);
    expect(find.text(l.commonUndo), findsNothing);
  });

  testWidgets('Kaydi ac: detay acilir, geri donunce sohbet durur, ses kesilir',
      (tester) async {
    await pump(tester);
    api.chat.add((_) => reply(text: 'Girdim.', cards: [paymentJson()]));
    cubit.send('Tahsilat gir', voice: true);
    await frames(tester);
    expect(audio.playing, isTrue);
    await tester.ensureVisible(find.text(l.assistantOpenRecord));
    await tester.tap(find.text(l.assistantOpenRecord));
    await frames(tester);
    expect(audio.playing, isFalse);
    expect(find.text('Girdim.'), findsNothing);
    expect(api.requests.map((r) => r.path), contains('/payments/p1'));
    // Kabuk basligi ve hub acilan ekrana gore: sohbet basligi kalmaz.
    expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.text(l.assistantTitle)),
        findsNothing);
    await tester.tap(find.byTooltip(l.coreShellBack));
    await tester.pumpAndSettle();
    expect(find.text('Girdim.'), findsOneWidget);
    expect(find.text('Tahsilat · THS-0148'), findsOneWidget);
    expect(audio.played, hasLength(1));
  });

  testWidgets('secim: etiket + selection gider, eski secim kapanir',
      (tester) async {
    await pump(tester);
    api.chat
      ..add((_) => reply(text: 'Hangisi?', cards: [choiceJson()]))
      ..add((_) => reply(text: 'Girdim.'));
    await say(tester, 'Yılmaz’dan 5.000 aldım');
    await tester.tap(find.text('Yılmaz İnşaat'));
    await tester.pumpAndSettle();
    expect(api.bodies(_chat).last['message'], 'Yılmaz İnşaat');
    expect((api.bodies(_chat).last['selection'] as Map)['id'], 'c3');
    await tester.tap(find.text('Ahmet Yılmaz'));
    await tester.pumpAndSettle();
    expect(api.bodies(_chat), hasLength(2));
  });

  testWidgets('liste satiri hedef modulun detayini acar', (tester) async {
    await pump(tester);
    api.chat.add((_) => reply(cards: [listJson()]));
    await say(tester, 'Bugün ne var');
    expect(find.text(l.assistantMore), findsOneWidget);
    await tester.tap(find.text('Yılmaz Ticaret ziyareti'));
    await frames(tester);
    expect(api.requests.map((r) => r.path), contains('/visits/v1'));
  });

  group('yaniti bildir', () {
    const path = '/assistant/reports';

    Future<void> openDialog(WidgetTester tester, String button) async {
      await tester.ensureVisible(find.text(button));
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text(l.assistantSend)));
      await tester.pumpAndSettle();
    }

    testWidgets('neden secilir, gonderilir; ikinci kez guncellenir',
        (tester) async {
      await pump(tester); // bilgilendirme yok / kabul edilmemis de olsa
      api.chat.add((_) => reply(text: 'Borcu yok.'));
      await say(tester, 'Borcu ne');
      await tester.pumpAndSettle();
      final button = find.ancestor(
          of: find.text(l.assistantReport), matching: find.byType(TextButton));
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));

      await openDialog(tester, l.assistantReport);
      expect(find.text(l.assistantReportInfo), findsOneWidget);
      await submit(tester); // nedensiz gitmez
      expect(find.text(l.assistantReportPickReason), findsOneWidget);
      expect(api.bodies(path), isEmpty);
      await tester.tap(find.text(l.assistantReportWrong));
      await tester.pump();
      expect(find.text(l.assistantReportPickReason), findsNothing);
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          ' Borcu var ');
      await submit(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l.assistantReportSent), findsOneWidget);
      expect(api.bodies(path).single,
          {'request_id': 'id-1', 'reason': 'wrong', 'note': 'Borcu var'});

      // Onceki secim dolu gelir; ayni yanitin bildirimi guncellenir.
      await openDialog(tester, l.assistantReported);
      expect(find.text('Borcu var'), findsOneWidget);
      await tester.tap(find.text(l.assistantReportOffensive));
      await submit(tester);
      expect(api.bodies(path).last,
          {'request_id': 'id-1', 'reason': 'offensive', 'note': 'Borcu var'});
    });

    testWidgets('hata pencerede gorunur, secim durur, tekrar gonderilir',
        (tester) async {
      await pump(tester, prepare: (a) => a.reports = false); // eski API: 404
      api.chat.add((_) => reply());
      await say(tester, 'Selam');
      await tester.pumpAndSettle();
      await openDialog(tester, l.assistantReport);
      await tester.tap(find.text(l.assistantReportOther));
      await submit(tester);
      expect(find.text(l.assistantReportUnavailable), findsOneWidget);
      for (final (answer, text) in [
        (offline, l.assistantNoticeFailedNetwork),
        (
          (RequestOptions _) => apiFail(429, 'rate_limited'),
          l.assistantReportRateLimited
        ),
        (
          (RequestOptions _) => apiFail(500, 'internal'),
          l.assistantReportFailed
        ),
      ]) {
        api.other['POST $path'] = answer;
        await submit(tester);
        expect(find.text(text), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
      }
      // Istek surerken ikinci istek ve kapatma yok.
      final gate = Completer<ResponseBody>();
      api.other['POST $path'] = (_) => gate.future;
      final before = api.bodies(path).length;
      final send = find.descendant(
          of: find.byType(AlertDialog), matching: find.text(l.assistantSend));
      await tester.tap(send);
      await frames(tester);
      await tester.tap(send, warnIfMissed: false);
      await tester.tapAt(const Offset(5, 5));
      await frames(tester);
      expect(api.bodies(path), hasLength(before + 1));
      expect(find.byType(AlertDialog), findsOneWidget);
      gate.complete(ok({'reported': true}));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l.assistantReported), findsOneWidget);
    });

    testWidgets('sunucudan gelen yanit bildirilir; yarida kalan bildirilmez',
        (tester) async {
      await pump(tester,
          notice: noticeJson(accepted: true),
          prepare: (a) => a.saved = savedJson([
                savedMessage('s1', 'Bir', reply: 'Yanıt'),
                savedMessage('s2', 'İki',
                    state: 'partial', cards: [paymentJson()]),
              ]));
      expect(find.text(l.assistantPartialFailure), findsOneWidget);
      expect(find.text(l.assistantReport), findsOneWidget);
      await openDialog(tester, l.assistantReport);
      await tester.tap(find.text(l.assistantReportWrong));
      await submit(tester);
      expect(api.bodies(path).single, {'request_id': 's1', 'reason': 'wrong'});
      // Baska kullaniciya "Bildirildi" kalmaz.
      cubit.bindUser('co2/u2');
      expect(cubit.state.reports, isEmpty);
      await tester.pumpAndSettle();
    });
  });

  group('bilgilendirme', () {
    void closed() {
      expect(find.text(l.assistantNoticeTitle), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip(l.assistantMic), findsNothing);
      expect(find.text(l.assistantIntro), findsNothing);
    }

    testWidgets('ilk giris: metin, Anladım, sonra sohbet', (tester) async {
      await pump(tester, notice: noticeJson());
      closed();
      expect(find.textContaining('kayıt kartlarını sunucumuzda 6 ay saklarız'),
          findsOneWidget);
      expect(find.text(l.assistantNoticePurpose), findsOneWidget);
      expect(find.text(l.assistantNoticeAi), findsOneWidget);
      expect(find.text(l.assistantNoticePrivate), findsOneWidget);
      expect(find.text(l.assistantNoticePrivacy), findsOneWidget);
      expect(speech.starts, 0);
      final before = api.requests.length;
      await tester.tap(find.text(l.assistantNoticeAccept));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantIntro), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(api.requests, hasLength(before + 2)); // kabul + acik sohbet
      // Tekrar giriste sunucu kabul edildi der.
      router.go('/home');
      await tester.pumpAndSettle();
      router.go(AssistantRoutes.chat);
      await tester.pumpAndSettle();
      expect(find.text(l.assistantNoticeTitle), findsNothing);
    });

    testWidgets('sure sunucudan; bilinmiyorsa suresiz cumle', (tester) async {
      for (final (days, want) in [
        (365, ' 365 gün saklarız'),
        (30, ' 1 ay saklarız'),
        (0, 'sunucumuzda saklarız'),
        (null, 'sunucumuzda saklarız'),
      ]) {
        await pump(tester, notice: noticeJson(days: days));
        expect(find.textContaining(want), findsOneWidget, reason: '$days');
      }
    });

    testWidgets('kabul edilmis ya da alan yok: dogrudan sohbet',
        (tester) async {
      for (final n in [noticeJson(accepted: true), null]) {
        await pump(tester, notice: n);
        expect(find.text(l.assistantNoticeTitle), findsNothing);
        expect(find.byType(TextField), findsOneWidget);
      }
    });

    testWidgets('kabul yazilamazsa hata gorunur, tekrar denenir',
        (tester) async {
      await pump(tester,
          notice: noticeJson(),
          prepare: (a) => a.other['POST /assistant/notice'] =
              (_) => apiFail(500, 'internal'));
      await tester.tap(find.text(l.assistantNoticeAccept));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantNoticeFailed), findsOneWidget);
      closed();
      api.other.clear();
      await tester.tap(find.text(l.assistantNoticeAccept));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('geri: kabul etmeden cikilir', (tester) async {
      await pump(tester, notice: noticeJson(), at: '/home');
      await tester.tap(find.byKey(const ValueKey('hub-assistant')));
      await tester.pumpAndSettle();
      closed();
      await tester.tap(find.byTooltip(l.coreShellBack));
      await tester.pumpAndSettle();
      expect(find.text('ana sayfa'), findsOneWidget);
      expect(api.bodies('/assistant/notice'), isEmpty);
    });

    testWidgets('durum okunana kadar alan yok; hatada tekrar dene',
        (tester) async {
      await pump(tester,
          prepare: (a) => a.other['GET /assistant/status'] = offline);
      expect(find.byType(TextField), findsNothing);
      expect(find.text(l.assistantNoticeFailedNetwork), findsOneWidget);
      api.other.clear();
      api.notice = noticeJson();
      await tester.tap(find.text(l.commonRetry));
      await tester.pumpAndSettle();
      closed();
    });

    testWidgets(
        'ekran acikken kullanici degisir: yarim metin ve mikrofon gider',
        (tester) async {
      await pump(tester, notice: noticeJson(accepted: true));
      await tester.enterText(find.byType(TextField), 'gizli taslak');
      await tester.pump();
      api.notice = noticeJson();
      cubit.bindUser('co2/u2');
      await tester.pumpAndSettle();
      closed();
      await tester.tap(find.text(l.assistantNoticeAccept));
      await tester.pumpAndSettle();
      expect(find.text('gizli taslak'), findsNothing);
      // Dinlerken yeni surum cikarsa mikrofon kapanir.
      await tester.tap(find.byTooltip(l.assistantMic));
      await frames(tester);
      api.notice = noticeJson(version: 2);
      cubit.loadStatus();
      await tester.pumpAndSettle();
      expect(speech.cancels, 1);
      closed();
    });
  });

  group('dikte', () {
    testWidgets('izin yalniz dokununca; Gonder sesli kaynakla gider',
        (tester) async {
      await pump(tester);
      expect(speech.starts, 0);
      await tester.tap(find.byTooltip(l.assistantMic));
      await frames(tester);
      expect(speech.starts, 1);
      expect(find.text(l.assistantListening), findsOneWidget);
      speech.onText('Yılmaz’dan beş bin nakit');
      speech.onEnd();
      await tester.pumpAndSettle();
      expect(find.text('Yılmaz’dan beş bin nakit'), findsOneWidget);
      expect(find.text(l.assistantListenPaused), findsOneWidget);
      // Dinleme bitti ama kendiliginden gonderilmedi.
      expect(api.bodies(_chat), isEmpty);
      api.chat.add((_) => reply(text: 'Girdim.', speech: 'Girdim'));
      await tester.tap(find.text(l.assistantSend));
      await frames(tester);
      expect(api.bodies(_chat).single['source'], 'voice');
      expect(audio.played, ['mp3:Girdim']);
      expect(find.text(l.assistantReadStop), findsOneWidget);
      await tester.tap(find.text(l.assistantReadStop));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantReadAloud), findsOneWidget);
    });

    testWidgets('Vazgeç ve geri: gonderilmez, sohbette kalinir',
        (tester) async {
      await pump(tester);
      for (final close in [
        () => tester.tap(find.text(l.commonCancelForm)),
        () => tester.tap(find.byTooltip(l.coreShellBack)),
      ]) {
        await tester.tap(find.byTooltip(l.assistantMic));
        await frames(tester);
        speech.onText('vazgeçildi');
        await frames(tester);
        await close();
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
      }
      expect(speech.cancels, 2);
      expect(api.bodies(_chat), isEmpty);
    });

    testWidgets('arka plana gecince mikrofon kapanir', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip(l.assistantMic));
      await frames(tester);
      speech.onText('yarım');
      final b = tester.binding;
      // Izin penceresi: yalniz inactive, dinleme surer.
      b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(speech.cancels, 0);
      b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(speech.cancels, 1);
      b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('yarım'), findsOneWidget);
    });

    testWidgets('izin reddi aciklanir', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip(l.assistantMic));
      await frames(tester);
      speech.onIssue(SpeechIssue.denied);
      await tester.pumpAndSettle();
      expect(find.text(l.assistantListenDenied), findsOneWidget);
    });

    testWidgets('desteklenmeyen tarayicida mikrofon yok', (tester) async {
      await pump(tester, mic: false);
      expect(find.byTooltip(l.assistantMic), findsNothing);
      expect(find.byTooltip(l.assistantSend), findsOneWidget);
    });

    testWidgets('sayfadan cikinca mikrofon birakilir', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip(l.assistantMic));
      await frames(tester);
      router.go('/home');
      await tester.pumpAndSettle();
      expect(speech.cancels, 1);
    });
  });

  group('ikon', () {
    Widget host(Widget icon, {bool reduce = false, bool ticker = true}) =>
        testApp(Builder(
            builder: (c) => MediaQuery(
                data: MediaQuery.of(c).copyWith(disableAnimations: reduce),
                child:
                    TickerMode(enabled: ticker, child: Center(child: icon)))));

    /// [seconds] boyunca cizilen kare sayisi.
    Future<int> drawn(WidgetTester tester, {int seconds = 6}) async {
      // Kurulumdan kalan kare sayilmasin.
      await tester.pump();
      await tester.pump();
      var n = 0;
      for (var i = 0; i < seconds * 60; i++) {
        await tester.binding.delayed(const Duration(microseconds: 16667));
        if (tester.binding.hasScheduledFrame) {
          n++;
          await tester.pump();
        }
      }
      return n;
    }

    testWidgets('her durumda pumpAndSettle takilmaz', (tester) async {
      for (final m in AssistantMood.values) {
        await tester.pumpWidget(host(AssistantIcon(mood: m, size: 24)));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('azaltilmis hareket ve gorunmez ekranda kare yok',
        (tester) async {
      const icon = AssistantIcon(mood: AssistantMood.speaking);
      await tester.pumpWidget(host(icon, reduce: true));
      expect(await drawn(tester, seconds: 1), 0);
      await tester.pumpWidget(host(icon, ticker: false));
      expect(await drawn(tester, seconds: 1), 0);
      await tester.pumpWidget(host(icon));
      expect(await drawn(tester, seconds: 1), greaterThan(20));
    });

    testWidgets('arka planda durur', (tester) async {
      await tester
          .pumpWidget(host(const AssistantIcon(mood: AssistantMood.listening)));
      final b = tester.binding;
      b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(await drawn(tester, seconds: 1), 0);
      b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(await drawn(tester, seconds: 1), greaterThan(20));
    });

    testWidgets('etiket: Asistan; dekoratifken okunmaz', (tester) async {
      await tester.pumpWidget(host(const AssistantIcon()));
      expect(find.bySemanticsLabel('Asistan'), findsOneWidget);
      await tester.pumpWidget(host(const AssistantIcon(decorative: true)));
      expect(find.bySemanticsLabel('Asistan'), findsNothing);
    });
  });

  group('sohbete devam', () {
    void Function(FakeAssistantApi) open(List<Map<String, dynamic>> m,
            {bool more = false}) =>
        (a) => a.saved = savedJson(m, more: more);
    final accepted = noticeJson(accepted: true);

    testWidgets('yuklenirken bos sohbet yanip sonmez; hata tekrar denenir',
        (tester) async {
      final gate = Completer<ResponseBody>();
      await pump(tester, at: '/home', notice: accepted, prepare: (a) {
        a.saved = savedJson([savedMessage('m1', 'selam', reply: 'Merhaba.')]);
        a.other['GET /assistant/conversation'] = (_) => gate.future;
      });
      router.go(AssistantRoutes.chat);
      await frames(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(l.assistantIntro), findsNothing);
      gate.complete(apiFail(500, 'internal'));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantStatusFailed), findsOneWidget);
      api.other.clear();
      await tester.tap(find.text(l.commonRetry));
      await tester.pumpAndSettle();
      expect(find.text('Merhaba.'), findsOneWidget);
    });

    testWidgets('uzun sohbet son mesajdan acilir', (tester) async {
      await pump(tester,
          notice: accepted,
          prepare: open([
            for (var i = 0; i < 40; i++)
              savedMessage('m$i', 'soru $i',
                  reply: 'yanıt $i', cards: i.isEven ? [quoteJson()] : []),
          ], more: true));
      expect(find.text('yanıt 39').hitTestable(), findsOneWidget);
    });

    testWidgets('silinmis kayit: "Silindi", dugme yok; onayli teklif',
        (tester) async {
      await pump(tester,
          notice: accepted,
          prepare: open([
            savedMessage('m1', 'a', reply: 'Tamam.', cards: [
              {...paymentJson(), 'status': 'deleted', 'can_cancel': false},
            ]),
          ]));
      expect(find.text(l.assistantStatusDeleted), findsOneWidget);
      expect(find.text(l.assistantOpenRecord), findsNothing);
      expect(find.text(l.commonUndo), findsNothing);
      await pump(tester,
          notice: accepted,
          prepare: open([
            savedMessage('m1', 'a', reply: 'Tamam.', cards: [
              {...quoteJson(), 'status': 'confirmed', 'can_cancel': false},
            ]),
          ]));
      expect(find.text(l.assistantStatusConfirmed), findsOneWidget);
      expect(find.text(l.assistantQuoteNote), findsNothing);
    });

    testWidgets('"+": yarim is varsa sorar', (tester) async {
      await pump(tester,
          notice: accepted,
          prepare: open([
            savedMessage('m1', 'a',
                reply: 'Hangi müşteri?',
                awaiting: 'choice',
                cards: [choiceJson()]),
          ]));
      await tester.tap(find.byTooltip(l.assistantNewChat));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantUnfinishedTitle), findsOneWidget);
      expect(find.text(l.assistantUnfinishedAwaiting), findsOneWidget);
      await tester.tap(find.text(l.assistantUnfinishedBack));
      await tester.pumpAndSettle();
      expect(find.text('Hangi müşteri?'), findsWidgets);
      expect(api.bodies('/assistant/conversation/close'), isEmpty);
      await tester.tap(find.byTooltip(l.assistantNewChat));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.assistantUnfinishedStart));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantIntro), findsOneWidget);
      expect(api.bodies('/assistant/conversation/close'), [
        {'conversation_id': 'sunucu-1'}
      ]);
    });

    testWidgets('"+": is bittiyse sormaz; kapatilamazsa sohbet kalir',
        (tester) async {
      await pump(tester,
          notice: accepted,
          prepare: (a) => a
            ..saved = savedJson([savedMessage('m1', 'a', reply: 'Merhaba.')])
            ..other['POST /assistant/conversation/close'] = offline);
      await tester.tap(find.byTooltip(l.assistantNewChat));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantUnfinishedTitle), findsNothing);
      expect(find.text(l.assistantNewChatFailed), findsOneWidget);
      expect(find.text('Merhaba.'), findsOneWidget);
      // Gonderilmemis metin: sorar ve ekrandan cikip donunce durur.
      await tester.enterText(find.byType(TextField), 'yarım cümle');
      router.go('/home');
      await tester.pumpAndSettle();
      router.go(AssistantRoutes.chat);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'yarım cümle'), findsOneWidget);
      api.other.clear();
      await tester.tap(find.byTooltip(l.assistantNewChat));
      await tester.pumpAndSettle();
      expect(find.text(l.assistantUnfinishedDraft), findsOneWidget);
      await tester.tap(find.text(l.assistantUnfinishedStart));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'yarım cümle'), findsNothing);
    });

    testWidgets('30 dk dolunca sohbet kalkar, yazilan metin alanda kalir',
        (tester) async {
      await pump(tester, notice: accepted);
      api.chat.add((_) => reply(text: 'Merhaba.', expiresIn: 1800));
      await say(tester, 'selam');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'yazıyorum');
      api.ended = true;
      await tester.pump(const Duration(minutes: 29));
      await tester.pumpAndSettle();
      expect(find.text('Merhaba.'), findsOneWidget);
      await tester.pump(const Duration(minutes: 2));
      await tester.pumpAndSettle();
      expect(find.text('Merhaba.'), findsNothing);
      expect(find.widgetWithText(TextField, 'yazıyorum'), findsOneWidget);
    });
  });

  group('onay karti', () {
    testWidgets('ozet, kisi, onayla', (tester) async {
      await pump(tester);
      api.chat
        ..add((_) => reply(
            text: 'Özet: uzun metin. Onaylıyor musun?',
            awaiting: 'confirm',
            cards: [confirmJson()]))
        ..add((_) => reply(text: 'Tahsilat kaydedildi.', cards: [
              paymentJson()
            ], confirmations: [
              {'id': 'k1', 'status': 'done'}
            ]));
      await say(tester, 'murattan 1000 lira nakit');
      await tester.pumpAndSettle();
      // Metin ozeti kartla birlikte iki kez yazilmaz.
      expect(find.textContaining('uzun metin'), findsNothing);
      expect(
          find.textContaining('Marsoft firmasının bağlantısı'), findsOneWidget);
      expect(find.text('Bağlantı: Murat Arslan'), findsOneWidget);
      expect(find.text('1.000,00 TRY'), findsOneWidget);
      expect(find.text('Merkez kasa'), findsOneWidget);
      expect(find.text(l.assistantConfirmPending), findsOneWidget);
      expect(find.text(l.assistantOpenRecord), findsNothing);
      await tester.tap(find.text(l.assistantConfirmYes));
      await tester.pumpAndSettle();
      expect(api.bodies(_chat).last['confirmation'],
          {'id': 'k1', 'decision': 'confirm'});
      expect(find.text(l.assistantConfirmDone), findsOneWidget);
      expect(find.widgetWithText(FilledButton, l.assistantConfirmYes),
          findsNothing);
      expect(find.text(l.commonUndo), findsOneWidget);
    });

    testWidgets('hatirlatilan ozette dugme yalniz son kartta; islenmiste yok',
        (tester) async {
      await pump(tester,
          notice: noticeJson(accepted: true),
          prepare: (a) => a.saved = savedJson([
                savedMessage('m1', 'a',
                    reply: 'x', awaiting: 'confirm', cards: [confirmJson()]),
                savedMessage('m2', 'b',
                    reply: 'y', awaiting: 'confirm', cards: [confirmJson()]),
              ]));
      expect(find.text(l.assistantConfirmYes), findsOneWidget);
      for (final (st, label) in [
        ('cancelled', l.assistantConfirmCancelled),
        ('superseded', l.assistantConfirmSuperseded),
        ('expired', l.assistantConfirmExpired),
      ]) {
        await pump(tester,
            notice: noticeJson(accepted: true),
            prepare: (a) => a.saved = savedJson([
                  savedMessage('m1', 'a', cards: [confirmJson(status: st)])
                ]));
        expect(find.text(label), findsOneWidget);
        expect(find.text(l.assistantConfirmYes), findsNothing);
      }
    });
  });
}
