import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/l10n/l10n.dart';
import 'package:hanio_app/core/di/locator.dart';
import 'package:hanio_app/core/network/dio_client.dart';
import 'package:hanio_app/core/shell/hub_inset.dart';
import 'package:hanio_app/core/storage/token_storage.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/auth/data/auth_repository.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/auth/logic/auth_cubit.dart';
import 'package:hanio_app/features/notifications/logic/unread_badge_cubit.dart';
import 'package:hanio_app/features/onboarding/data/onboarding_repository.dart';
import 'package:hanio_app/features/onboarding/logic/onboarding_cubit.dart';
import 'package:hanio_app/features/settings/logic/settings_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_fonts.dart';
import 'fake_api.dart';

/// Yerlesim matrisi: her ekran bu boyut x tema x yazi olcegi
/// kombinasyonlarinda pompalanir; hicbirinde Flutter hatasi (RenderFlex
/// overflow, sinirsiz kisit vb.) olmamali. Piksel golden'larinin yerine
/// gecer. Yazi tipi gercek Figtree'dir (app_fonts.dart); test yazi tipiyle
/// olculer gercekten genis cikar ve sahte tasmalar bulunurdu.
///
/// Tembel listeler icin her kaydirilabilir alan sona kadar kaydirilir
/// ([sweepScrollables]), ekran disindaki tasmalar da yakalanir.
/// Calistirma: `flutter test test/layout`; eslesmeyen sahte API isteklerini
/// gormek icin `--dart-define=LAYOUT_DEBUG=true`.
const kLayoutSizes = [Size(320, 640), Size(360, 780), Size(1280, 800)];
const kTextScales = [1.0, 1.3];

/// Testlerde oturum acmis kullanici (owner: maas/vergi gibi owner'a ozel
/// bolumler de cizilsin).
const kLayoutUser = User(
    id: 'u1',
    companyId: 'co1',
    email: 'ayse@ornek.com',
    name: 'Ayşe Nur Karaosmanoğlu',
    role: 'owner');

/// Matristeki tek bir kombinasyon.
class LayoutCase {
  const LayoutCase(this.size, this.dark, this.scale);
  final Size size;
  final bool dark;
  final double scale;

  bool get wide => size.width >= 900;

  /// Test adinda ve [layoutMatrix] `skip` anahtarinda kullanilan kimlik:
  /// `320x640 light x1.3`.
  String get id =>
      '${size.width.toInt()}x${size.height.toInt()} ${dark ? 'dark' : 'light'} x$scale';

  @override
  String toString() => id;
}

/// [layoutMatrix] `skip` haritasi uretir: verilen boyut x olcek
/// kombinasyonlarinin acik ve koyu temasi [reason] ile atlanir.
Map<String, String> skipCases(String reason,
        {List<Size> sizes = const [Size(320, 640), Size(360, 780)],
        List<double> scales = kTextScales}) =>
    {
      for (final size in sizes)
        for (final dark in [false, true])
          for (final scale in scales) LayoutCase(size, dark, scale).id: reason,
    };

/// [name] ekranini matristeki her kombinasyon icin ayri bir testWidgets
/// olarak pompalar ve hata olmadigini dogrular.
///
/// - [build]: her testte yeni sayfa (mock repository'ler de taze olsun).
/// - [api]: `sl<DioClient>()` kullanan sayfalar icin sahte HTTP yanitlari.
/// - [shell]: gercek kabugu taklit eder (Scaffold icinde): dar ekranda ustte
///   56 px appbar ve altta yuzen hub serit payi ([hub]), geniste ust bant.
/// - [skip]: kombinasyon kimligi ([LayoutCase.id]) -> neden. Gercek bir tasma
///   bulunup lib/ duzeltilene kadar suit'i yesil tutmak icin.
/// - [expectText]: pompaladiktan sonra ekranda olmasi gereken metin (veri
///   yuklendi, sayfa hata durumunda kalmadi).
/// - [interact]: pompaladiktan sonra ek adim (sekme acmak gibi); sonrasinda
///   da hata aranir.
void layoutMatrix(
  String name,
  Widget Function() build, {
  List<Size> sizes = kLayoutSizes,
  List<double> scales = kTextScales,
  List<bool> themes = const [false, true],
  FakeApi Function()? api,
  bool shell = true,
  bool hub = true,
  Map<String, String> skip = const {},
  String? expectText,
  Future<void> Function(WidgetTester tester, LayoutCase c)? interact,
}) {
  group('layout: $name', () {
    setUp(loadAppFonts);
    for (final size in sizes) {
      for (final dark in themes) {
        for (final scale in scales) {
          final c = LayoutCase(size, dark, scale);
          final reason = skip[c.id];
          testWidgets(reason == null ? c.id : '${c.id} [atlandi: $reason]',
              (tester) async {
            await pumpLayoutCase(tester, c, build(),
                api: api?.call(),
                shell: shell,
                hub: hub,
                expectText: expectText,
                interact: interact);
          }, skip: reason != null);
        }
      }
    }
  });
}

/// Tek kombinasyonu pompalar; yakalanan tum Flutter hatalarini toplayip
/// bossa gecer. [layoutMatrix] disinda tek tek de kullanilabilir.
Future<void> pumpLayoutCase(
  WidgetTester tester,
  LayoutCase c,
  Widget page, {
  FakeApi? api,
  bool shell = true,
  bool hub = true,
  String? expectText,
  Future<void> Function(WidgetTester tester, LayoutCase c)? interact,
}) async {
  tester.view.physicalSize = c.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final fake = api ?? FakeApi();
  await _setupLocator(fake);

  // Aciklama hata aninda uretilir: sonra render nesnesi dispose olur.
  final errors = <String>[];
  var loaded = true;
  final previous = FlutterError.onError;
  FlutterError.onError = (d) => errors.add(_describe(d));
  try {
    final prefs = await SharedPreferences.getInstance();
    final auth = AuthCubit(sl<AuthRepository>())..onAuthenticated(kLayoutUser);
    final router = GoRouter(
      initialLocation: '/x',
      routes: [
        GoRoute(
            path: '/x',
            builder: (_, __) =>
                shell ? ShellFrame(wide: c.wide, hub: hub, child: page) : page),
      ],
      // Sayfa icinden baska rotaya gidilirse hata yerine bos sayfa.
      errorBuilder: (_, s) => Scaffold(body: Text('rota: ${s.uri}')),
    );
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider.value(value: auth),
        BlocProvider(create: (_) => OnboardingCubit(sl())),
        BlocProvider(create: (_) => SettingsCubit(prefs)),
        BlocProvider(create: (_) => UnreadBadgeCubit()),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: c.dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(c.scale)),
            // main.dart'taki zemin (doku goruntusu haric).
            child: ColoredBox(
                color: context.palette.background,
                child: child ?? const SizedBox()),
          );
        },
      ),
    ));
    await settle(tester);
    // Veri gercekten yuklendi mi (sayfa hata/bos durumda kalmasin).
    // Ekranin altindaysa kaydirirken gorunur olmasi da yeter.
    loaded = expectText == null || _hasText(expectText);
    await sweepScrollables(tester,
        onStep: () => loaded = loaded || _hasText(expectText!));
    if (interact != null) {
      await _scrollToTop(tester);
      await interact(tester, c);
      await settle(tester);
      await sweepScrollables(tester);
    }
    // Bekleyen debounce/zamanlayicilar bitsin, sonra agaci kaldir.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  } finally {
    FlutterError.onError = previous;
  }
  final pending = tester.takeException();
  if (pending != null) {
    errors.add(pending.toString().split('\n').take(2).join(' | '));
  }
  if (fake.unmatched.isNotEmpty && _debugUnmatched) {
    debugPrint('[layout] eslesmeyen istekler (${c.id}): '
        '${fake.unmatched.toSet().join(', ')}');
  }
  expect(loaded, isTrue,
      reason: '"$expectText" ekranda yok (veri yuklenmedi): ${c.id}; '
          'eslesmeyen istekler: ${fake.unmatched.toSet()}');
  expect(errors, isEmpty, reason: 'Yerlesim hatasi: ${c.id}');
}

/// Metin, Text/RichText ya da bir alanin (EditableText) degerinde var mi.
bool _hasText(String text) => find
    .byWidgetPredicate((w) => switch (w) {
          Text(:final data, :final textSpan) =>
            (data ?? textSpan?.toPlainText() ?? '').contains(text),
          RichText(text: final span) => span.toPlainText().contains(text),
          EditableText(:final controller) => controller.text.contains(text),
          _ => false,
        })
    .evaluate()
    .isNotEmpty;

/// Gelistirirken `--dart-define=LAYOUT_DEBUG=true` ile eslesmeyen istekler
/// yazdirilir.
const _debugUnmatched = bool.fromEnvironment('LAYOUT_DEBUG');

String _describe(FlutterErrorDetails d) {
  final text = d.exceptionAsString().split('\n').take(2).join(' | ');
  // "The relevant error-causing widget was: Row file:///.../x.dart:12:7":
  // tasan widget'in kaynak konumu (lib/ ya da test/ altinda).
  final full = d.toString();
  final at = RegExp(r'(lib|test)/[\w/]+\.dart:\d+:\d+')
      .allMatches(full)
      .map((m) => m.group(0))
      .toSet()
      .take(2)
      .join(', ');
  return at.isEmpty ? text : '$text @ $at';
}

/// pumpAndSettle; sonsuz animasyon (spinner, shimmer) varsa sinirli kare.
Future<void> settle(WidgetTester tester) async {
  try {
    await tester.pumpAndSettle(const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
  } on FlutterError catch (e) {
    if (!e.message.contains('pumpAndSettle timed out')) rethrow;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

/// Tembel listeler (ListView) ekran disindaki cocuklari kurmaz; tasma
/// orada kalirsa gorunmez. Her kaydirilabilir alani sona kadar adim adim
/// kaydirir ki tum icerik en az bir kez yerlestirilsin.
Future<void> sweepScrollables(WidgetTester tester,
    {int maxSteps = 80, void Function()? onStep}) async {
  for (var step = 0; step < maxSteps; step++) {
    var moved = false;
    final states = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .toList(growable: false);
    for (final s in states) {
      if (!s.mounted) continue;
      final pos = s.position;
      if (!pos.hasContentDimensions || !pos.hasPixels) continue;
      if (pos.pixels >= pos.maxScrollExtent - 0.5) continue;
      final next = (pos.pixels + pos.viewportDimension * 0.8)
          .clamp(pos.minScrollExtent, pos.maxScrollExtent);
      pos.jumpTo(next);
      moved = true;
    }
    if (!moved) break;
    await tester.pump(const Duration(milliseconds: 50));
    onStep?.call();
  }
  await settle(tester);
}

Future<void> _scrollToTop(WidgetTester tester) async {
  for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (s.mounted && s.position.hasPixels) {
      s.position.jumpTo(s.position.minScrollExtent);
    }
  }
  await tester.pump();
}

Future<void> _setupLocator(FakeApi api) async {
  SharedPreferences.setMockInitialValues({});
  await sl.reset();
  final storage = TokenStorage(secureEnabled: false);
  final client = DioClient(storage);
  client.dio.httpClientAdapter = api;
  client.public.httpClientAdapter = api;
  sl.registerSingleton<TokenStorage>(storage);
  sl.registerSingleton<DioClient>(client);
  sl.registerSingleton<AuthRepository>(AuthRepository(client, storage));
  sl.registerSingleton<OnboardingRepository>(
      OnboardingRepository(await SharedPreferences.getInstance()));
}

/// Gercek kabugun sayfaya biraktigi alani taklit eder (app_shell.dart):
/// sayfa her zaman bir kabuk Scaffold'unun (Material) icinde durur. Dar
/// ekranda ust appbar + alttaki hub payi ([HubInset]), geniste ust bant.
/// Sayfa yalniz govdeyi cizer.
class ShellFrame extends StatelessWidget {
  const ShellFrame(
      {super.key, required this.wide, required this.child, this.hub = true});
  final bool wide;
  final bool hub;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (!wide) {
      return Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: ColoredBox(color: p.primary, child: const SizedBox.expand()),
        ),
        body: HubInset(
          height:
              hub ? HubInset.hubHeight + HubInset.hubBottom + HubInset.gap : 0,
          child: child,
        ),
      );
    }
    return Scaffold(
      body: Column(children: [
        ColoredBox(
            color: p.primary,
            child: const SizedBox(height: 64, width: double.infinity)),
        Expanded(child: child),
      ]),
    );
  }
}
