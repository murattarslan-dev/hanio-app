import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../config/module_registry.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/dashboard/presentation/widgets/profile_menu.dart'
    show initialsOf;
import '../responsive/responsive_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/hanio_logo.dart';
import '../widgets/unsaved_changes_guard.dart';
import 'global_search.dart';
import 'hub_inset.dart';
import 'shell_actions.dart';
import '../../features/calendar/calendar_module.dart';
import '../../features/dashboard/dashboard_module.dart';
import '../../features/leads/leads_module.dart';
import '../../features/notifications/logic/notification_labels.dart'
    show unreadBadgeText;
import '../../features/notifications/logic/unread_badge_cubit.dart';
import '../../features/notifications/notifications_module.dart';
import '../../features/orders/orders_module.dart';
import '../../features/payments/payments_module.dart';
import '../../features/returns/returns_module.dart';
import '../../features/settings/settings_module.dart';
import '../../features/stock/stock_module.dart';
import '../../features/visits/visits_module.dart';

/// Geniş ekranda üstte teal band + yatay menü; dar ekranda alta yüzen "hub".
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Konumu router'dan CANLI oku. ShellRoute builder'a bir kez gecirilen
    // location, nested bir moduldan POP ile donuldugunde bayat kaliyordu
    // (icerik guncelleniyor ama appbar geri+baslik'te takili kaliyordu).
    // GoRouterState.of(context) reaktif oldugu icin pop'ta da appbar
    // (home'da logo, digerlerinde geri+baslik) dogru guncellenir.
    final location = GoRouterState.of(context).uri.path;
    final Widget shell = !isWide(context)
        ? _MobileShell(location: location, child: child)
        : Scaffold(
            body: Column(children: [
              _TopBand(location: location),
              Expanded(child: child),
            ]),
          );
    // Ctrl+K / Cmd+K: global arama (web ve klavyeli cihazlar).
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showGlobalSearch(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            showGlobalSearch(context),
      },
      child: Focus(autofocus: true, child: shell),
    );
  }
}

// ======================= Shell appbar (mobil, tek dis appbar) =======================
/// home -> logo + "Hanio" (geri yok). Diger ekranlar -> geri + baslik.
/// Geri: mumkunse stack pop, degilse /home.
PreferredSizeWidget _shellAppBar(BuildContext context, String location,
    {List<Widget> actions = const [], String? title}) {
  final palette = context.palette;
  // Appbar + status bar teal. Home header (dashboard _TopBar) ile birebir ayni
  // renk: palette.primary. Boylece home'da appbar ile teal band arasinda dikis
  // (renk farki) olusmaz.
  final bg = palette.primary;
  const fg = Colors.white;
  const overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light, // Android: beyaz ikon
    statusBarBrightness: Brightness.dark, // iOS: beyaz ikon
  );

  final isHome = location == '/home';
  if (isHome) {
    return AppBar(
      backgroundColor: bg,
      foregroundColor: fg,
      systemOverlayStyle: overlay,
      titleSpacing: 16,
      actions: [
        IconButton(
          tooltip: 'Ara',
          icon: const Icon(Icons.search),
          onPressed: () => showGlobalSearch(context),
        ),
        _BellBadge(
          child: IconButton(
            tooltip: 'Bildirimler',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.goNotifications(),
          ),
        ),
        const SizedBox(width: 6),
      ],
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: const HanioLogo(size: 18, color: fg),
        ),
        const SizedBox(width: 10),
        const Text('Hanio',
            style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 19,
                letterSpacing: -0.3)),
      ]),
    );
  }
  return AppBar(
    backgroundColor: bg,
    foregroundColor: fg,
    systemOverlayStyle: overlay,
    leading: IconButton(
      tooltip: 'Geri',
      icon: const Icon(Icons.arrow_back),
      // maybePop: sayfanin PopScope'u (kaydedilmemis degisiklik) devreye girer.
      onPressed: () => shellBack(context),
    ),
    // Ekranin kaydettigi eylemler (orn. liste "Ekle"); bkz. ShellAppBarActions.
    actions: [...actions, if (actions.isNotEmpty) const SizedBox(width: 4)],
    title: Text(
        title ??
            _shellTitleFor(location,
                query: GoRouterState.of(context).uri.queryParameters),
        style: const TextStyle(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: 19,
            letterSpacing: -0.3)),
  );
}

/// Kabuk geri oku: once sayfanin PopScope'una sorar (maybePop); yigin bossa
/// (derin linkle acilmis sayfa) kirli form onayindan sonra ana sayfaya.
Future<void> shellBack(BuildContext context) async {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    await router.routerDelegate.popRoute();
    return;
  }
  if (!await UnsavedChangesGuard.allowLeave(context)) return;
  if (context.mounted) context.goHome();
}

/// Konumdan baslik uretir (sayfalar artik kendi appbar'ini tasimaz).
String _shellTitleFor(String loc, {Map<String, String> query = const {}}) {
  if (loc == '/home') return 'Hanio';
  // Tahsilat formu odeme / gider olarak acildiysa basligi da oyle.
  if (loc == PaymentRoutes.create) {
    return query['direction'] == 'out' ? 'Yeni Ödeme' : 'Yeni Tahsilat';
  }
  const exact = {
    '/home/settings': 'Ayarlar',
    '/home/notifications': 'Bildirimler',
    '/home/notifications/prefs': 'Bildirim Tercihleri',
    '/home/calendar': 'Takvim',
    '/home/document-template': 'Belge Şablonu',
    '/home/contracts': 'Sözleşmeler',
    '/home/contracts/new': 'Yeni Sözleşme',
    '/home/team': 'Ekip / Çalışanlar',
    '/home/sessions': 'Oturumlar',
    '/home/privacy-notice': 'KVKK Aydınlatma Metni',
    '/home/m/payments/cash-accounts': 'Kasalar',
    PaymentRoutes.collections: 'Tahsilat Takibi',
    PaymentRoutes.insights: 'Gelir / Gider',
    '/home/stock-movements': 'Depo Hareketleri',
    StockRoutes.receipts: 'Stok Girişleri',
    StockRoutes.receiptCreate: 'Stok Girişi',
    StockRoutes.counts: 'Sayımlar',
    StockRoutes.expiringAll: 'SKT Yaklaşan',
    '/home/survey-questions': 'Anket Soruları',
    ReturnRoutes.create: 'İade Oluştur',
    ReturnRoutes.exchange: 'Değişim Gir',
    ReturnRoutes.scan: 'Barkod Tara',
  };
  final e = exact[loc];
  if (e != null) return e;
  if (loc.startsWith('/home/contracts/')) return 'Sözleşme';
  if (loc.startsWith('${StockRoutes.receipts}/')) return 'Giriş Belgesi';
  if (loc.startsWith('${StockRoutes.counts}/')) return 'Sayım';
  if (loc.startsWith('/home/notifications/')) return 'Günlük Rapor';
  if (loc.startsWith('/home/m/payments/cash-accounts/')) return 'Hesap Detayı';
  if (loc.startsWith('/home/m/payments/checks')) {
    return loc == '/home/m/payments/checks'
        ? 'Çek/Senet Portföyü'
        : 'Çek/Senet';
  }
  if (loc.startsWith('/home/m/')) {
    final parts = loc
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList(); // [home, m, <key>, ...]
    final key = parts.length > 2 ? parts[2] : '';
    final base = moduleByKey(key)?.title ?? key;
    if (parts.length <= 3) return base;
    final last = parts.last;
    if (last == 'new') return '$base · Yeni';
    if (last == 'edit') return '$base · Düzenle';
    return base;
  }
  return 'Hanio';
}

// ======================= MOBILE: alt yüzen hub + modül menüsü =======================
class _MobileShell extends StatefulWidget {
  const _MobileShell({required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  State<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<_MobileShell> {
  final _actions = ShellActions();

  @override
  void dispose() {
    _actions.dispose();
    super.dispose();
  }

  Future<void> _go(String route) async {
    if (!await UnsavedChangesGuard.allowLeave(context)) return;
    if (mounted) context.go(route);
  }

  /// Izgara butonu: modul + hizli islem menusunu gercek bir modal bottom
  /// sheet olarak acar (drag handle ile asagi surukleyerek kapatilabilir).
  void _openMenu(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      builder: (sheetCtx) => ClipRRect(
        // Yuvarlak ust koseleri kendimiz kirpiyoruz ki doku tasmasin/koseler
        // kaybolmasin. Handle da icerikte (dokunun ustunde).
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: DecoratedBox(
          // Hub arka planinda saman kagidi dokusu (acik tema).
          decoration: BoxDecoration(
            color: surface,
            image: DecorationImage(
              image: AssetImage(isDark
                  ? 'assets/textures/hay_dark.png'
                  : 'assets/textures/hay.png'),
              repeat: ImageRepeat.repeat,
            ),
          ),
          child: _MenuSheet(
            onGo: (route) {
              Navigator.of(sheetCtx).pop();
              _go(route);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tek dis appbar: home'da logo+ad, diger tum ekranlarda geri+baslik.
    // Ekranlar (widget.child) bu appbar'in ve yuzen hub'in arkasindan gecer.
    // Hub yalniz ana sayfa ve liste ekranlarinda; detay/formlarda ve klavye
    // acikken gizli (form alanlarinin ustunu kapatmasin).
    final mq = MediaQuery.of(context);
    final showHub = shellShowsHub(widget.location) && mq.viewInsets.bottom == 0;
    final inset = showHub
        ? HubInset.hubHeight +
            HubInset.hubBottom +
            HubInset.gap +
            mq.viewPadding.bottom
        : 0.0;
    return ListenableBuilder(
      listenable: _actions,
      builder: (context, _) => Scaffold(
        appBar: _shellAppBar(context, widget.location,
            actions: _actions.actionsFor(widget.location),
            title: _actions.titleFor(widget.location)),
        body: Stack(children: [
          Positioned.fill(
            child: ShellActionsScope(
              actions: _actions,
              child: HubInset(height: inset, child: widget.child),
            ),
          ),
          if (showHub)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: HubInset.hubBottom),
                  child: Center(child: _hub(context)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _hub(BuildContext context) {
    final band = context.palette.primary;
    return Material(
      color: band,
      borderRadius: BorderRadius.circular(999),
      elevation: 8,
      shadowColor: Colors.black45,
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => _go(HomeRoutes.home),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(17, 8, 14, 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.home_outlined, color: Colors.white, size: 18),
                SizedBox(width: 9),
                Text('Anasayfa',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5)),
              ]),
            ),
          ),
          Material(
            color: Colors.white.withValues(alpha: 0.18),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _openMenu(context),
              // Ikon-yalniz dugme: ekran okuyucu ve uzun basma icin etiket.
              child: const Tooltip(
                message: 'Menü',
                child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.grid_view_rounded,
                        color: Colors.white, size: 20, semanticLabel: 'Menü')),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _MenuSheet extends StatelessWidget {
  const _MenuSheet({required this.onGo});
  final void Function(String route) onGo;

  static const _quick = [
    (Icons.location_on_outlined, 'Ziyaret gir', VisitRoutes.create),
    (
      Icons.account_balance_wallet_outlined,
      'Tahsilat al',
      PaymentRoutes.create
    ),
    (Icons.event_note_outlined, 'Tahsilat takibi', PaymentRoutes.collections),
    (Icons.receipt_outlined, 'Gider gir', PaymentRoutes.createExpense),
    (Icons.person_add_alt_1_outlined, 'Aday öner', LeadRoutes.create),
    (Icons.receipt_long_outlined, 'Teklif oluştur', OrderRoutes.create),
    (Icons.assignment_return_outlined, 'İade oluştur', ReturnRoutes.create),
    (Icons.swap_horiz, 'Değişim gir', ReturnRoutes.exchange),
    (Icons.qr_code_scanner, 'Barkod tara', ReturnRoutes.scan),
    (Icons.move_to_inbox_outlined, 'Stok girişi', StockRoutes.receiptCreate),
    (Icons.event_busy_outlined, 'SKT yaklaşan', StockRoutes.expiringAll),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.palette;
    final user = context.select((AuthCubit c) => c.state.user);

    // Ikon arka plani yok — sade, primary renkli ikon.
    Widget chip(IconData icon) => Icon(icon, color: p.primary, size: 24);

    Widget sectionLabel(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Text(t.toUpperCase(),
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: scheme.outline)),
        );

    final mods = <(IconData, String, String)>[
      (Icons.home_outlined, 'Anasayfa', HomeRoutes.home),
      (Icons.calendar_month_outlined, 'Takvim', CalendarRoutes.calendar),
      for (final c in kModuleConfigs) (c.icon, c.title, c.route),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // suruklenebilir tutamac (dokunun ustunde)
            Center(
              child: Container(
                width: 42,
                height: 5,
                margin: const EdgeInsets.only(top: 8, bottom: 14),
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            // profil
            Material(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onGo(SettingsRoutes.settings),
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Row(children: [
                    CircleAvatar(
                        radius: 23,
                        backgroundColor: p.primary,
                        child: Text(initialsOf(user?.name),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800))),
                    const SizedBox(width: 13),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(user?.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15.5)),
                          Text('Rol: ${user?.role ?? '-'}',
                              style: TextStyle(
                                  fontSize: 12.5, color: scheme.outline)),
                        ])),
                    Icon(Icons.chevron_right, color: scheme.outline),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 20),
            sectionLabel('Hızlı işlemler'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 3.6,
              children: [
                for (final q in _quick)
                  _tileBtn(context, () => onGo(q.$3), chip(q.$1), q.$2),
              ],
            ),
            const SizedBox(height: 20),
            sectionLabel('Modüller'),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
              children: [
                for (final m in mods)
                  _modBtn(context, () => onGo(m.$3), chip(m.$1), m.$2),
              ],
            ),
          ]),
    );
  }

  Widget _tileBtn(
      BuildContext context, VoidCallback onTap, Widget chip, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(children: [
            chip,
            const SizedBox(width: 10),
            Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis)),
          ]),
        ),
      ),
    );
  }

  Widget _modBtn(
      BuildContext context, VoidCallback onTap, Widget chip, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            chip,
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

// ======================= WIDE: üst teal band =======================
class _TopBand extends StatelessWidget {
  const _TopBand({required this.location});
  final String location;

  bool _isSelected(String route) {
    if (route == '/home') return location == '/home';
    return location == route || location.startsWith('$route/');
  }

  @override
  Widget build(BuildContext context) {
    final band = context.palette.primary;
    final user = context.select((AuthCubit c) => c.state.user);

    final items = <(IconData, String, String)>[
      (Icons.dashboard_outlined, 'Genel Bakış', HomeRoutes.home),
      (Icons.calendar_month_outlined, 'Takvim', CalendarRoutes.calendar),
      for (final c in kModuleConfigs) (c.icon, c.title, c.route),
    ];

    Widget navBtn(IconData icon, String label, String route) {
      final sel = _isSelected(route);
      return Padding(
        padding: const EdgeInsets.only(right: 3),
        child: Material(
          color:
              sel ? Colors.white.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              if (!await UnsavedChangesGuard.allowLeave(context)) return;
              if (context.mounted) context.go(route);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon,
                    size: 17,
                    color: Colors.white.withValues(alpha: sel ? 1 : 0.82)),
                const SizedBox(width: 7),
                Text(label,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: sel ? 1 : 0.82),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5)),
              ]),
            ),
          ),
        ),
      );
    }

    Widget iconBtn(IconData icon, String tip, VoidCallback onTap) => Container(
          margin: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: tip,
            child: Material(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(icon,
                        color: Colors.white, size: 18, semanticLabel: tip)),
              ),
            ),
          ),
        );

    return Container(
      color: band,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
              color: const Color(0xFF0C3A30),
              borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: const HanioLogo(size: 22, color: Color(0xFF57C79A)),
        ),
        const SizedBox(width: 11),
        const Text('Hanio',
            style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3)),
        const SizedBox(width: 16),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final it in items) navBtn(it.$1, it.$2, it.$3)
            ]),
          ),
        ),
        iconBtn(Icons.search, 'Ara (Ctrl+K)', () => showGlobalSearch(context)),
        _BellBadge(
            child: iconBtn(Icons.notifications_outlined, 'Bildirimler',
                () => context.goNotifications())),
        Container(
          margin: const EdgeInsets.only(left: 8),
          child: Material(
            color: Colors.white.withValues(alpha: 0.2),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () async {
                if (!await UnsavedChangesGuard.allowLeave(context)) return;
                if (context.mounted) context.goSettings();
              },
              child: SizedBox(
                width: 42,
                height: 42,
                child: Center(
                    child: Text(initialsOf(user?.name),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14))),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Zil dugmesinin ustune okunmamis bildirim rozeti (UnreadBadgeCubit).
class _BellBadge extends StatelessWidget {
  const _BellBadge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = unreadBadgeText(context.watch<UnreadBadgeCubit>().state);
    if (text == null) return child;
    final palette = context.palette;
    return Badge(
      label: Text(text),
      backgroundColor: palette.danger,
      textColor: Colors.white,
      offset: const Offset(-4, 4),
      child: child,
    );
  }
}
