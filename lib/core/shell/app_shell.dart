import 'package:material_ui/material_ui.dart';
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
import '../../features/assistant/assistant_module.dart';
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
import '../../features/activity/activity_module.dart';
import '../../features/settings/settings_module.dart';
import '../../features/stock/stock_module.dart';
import '../../features/visits/visits_module.dart';
import '../../l10n/l10n.dart';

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

  final l = context.l10n;
  final isHome = location == '/home';
  if (isHome) {
    return AppBar(
      backgroundColor: bg,
      foregroundColor: fg,
      systemOverlayStyle: overlay,
      titleSpacing: 16,
      actions: [
        IconButton(
          tooltip: l.coreSearchHint,
          icon: const Icon(Icons.search),
          onPressed: () => showGlobalSearch(context),
        ),
        _BellBadge(
          child: IconButton(
            tooltip: l.coreShellNotifications,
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
        Text('Hanio',
            style: context.type.headline.copyWith(
                color: fg, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
      ]),
    );
  }
  return AppBar(
    backgroundColor: bg,
    foregroundColor: fg,
    systemOverlayStyle: overlay,
    leading: IconButton(
      tooltip: l.coreShellBack,
      icon: const Icon(Icons.arrow_back),
      // maybePop: sayfanin PopScope'u (kaydedilmemis degisiklik) devreye girer.
      onPressed: () => shellBack(context),
    ),
    // Ekranin kaydettigi eylemler (orn. liste "Ekle"); bkz. ShellAppBarActions.
    actions: [...actions, if (actions.isNotEmpty) const SizedBox(width: 4)],
    title: Text(
        title ??
            _shellTitleFor(l, location,
                query: GoRouterState.of(context).uri.queryParameters),
        style: context.type.headline.copyWith(
            color: fg, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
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
String _shellTitleFor(AppLocalizations l, String loc,
    {Map<String, String> query = const {}}) {
  if (loc == '/home') return 'Hanio';
  // Tahsilat formu odeme / gider olarak acildiysa basligi da oyle.
  if (loc == PaymentRoutes.create) {
    return query['direction'] == 'out'
        ? l.coreShellTitleNewPaymentOut
        : l.coreShellTitleNewPaymentIn;
  }
  final exact = {
    '/home/settings': l.coreShellTitleSettings,
    '/home/notifications': l.coreShellNotifications,
    '/home/notifications/prefs': l.coreShellTitleNotificationPrefs,
    '/home/calendar': l.coreShellCalendar,
    ActivityRoutes.list: l.coreShellActivity,
    AssistantRoutes.chat: l.assistantTitle,
    '/home/document-template': l.coreShellTitleDocumentTemplate,
    '/home/contracts': l.coreShellTitleContracts,
    '/home/contracts/new': l.coreShellTitleNewContract,
    '/home/team': l.coreShellTitleTeam,
    '/home/sessions': l.coreShellTitleSessions,
    '/home/privacy-notice': l.coreShellTitlePrivacyNotice,
    '/home/credits': l.coreShellTitleCredits,
    '/home/m/payments/cash-accounts': l.coreShellTitleCashAccounts,
    PaymentRoutes.collections: l.coreShellTitleCollections,
    PaymentRoutes.insights: l.coreShellTitleInsights,
    '/home/stock-movements': l.coreShellTitleStockMovements,
    StockRoutes.receipts: l.coreShellTitleStockReceipts,
    StockRoutes.receiptCreate: l.coreShellTitleStockReceipt,
    StockRoutes.counts: l.coreShellTitleStockCounts,
    StockRoutes.expiringAll: l.coreShellTitleExpiring,
    '/home/survey-questions': l.coreShellTitleSurveyQuestions,
    ReturnRoutes.create: l.coreShellTitleReturnCreate,
    ReturnRoutes.exchange: l.coreShellTitleExchange,
    ReturnRoutes.scan: l.coreShellTitleScan,
  };
  final e = exact[loc];
  if (e != null) return e;
  if (loc.startsWith('/home/contracts/')) return l.coreShellTitleContract;
  if (loc.startsWith('${StockRoutes.receipts}/')) {
    return l.coreShellTitleReceiptDoc;
  }
  if (loc.startsWith('${StockRoutes.counts}/')) return l.coreShellTitleCount;
  if (loc.startsWith('/home/notifications/')) {
    return l.coreShellTitleDailyReport;
  }
  if (loc.startsWith('/home/m/payments/cash-accounts/')) {
    return l.coreShellTitleAccountDetail;
  }
  if (loc.startsWith('/home/m/payments/checks')) {
    return loc == '/home/m/payments/checks'
        ? l.coreShellTitleCheckPortfolio
        : l.coreShellTitleCheck;
  }
  if (loc.startsWith('/home/m/')) {
    final parts = loc
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList(); // [home, m, <key>, ...]
    final key = parts.length > 2 ? parts[2] : '';
    final mod = moduleByKey(key);
    final base = mod == null ? key : moduleTitle(l, mod);
    if (parts.length <= 3) return base;
    final last = parts.last;
    if (last == 'new') return l.coreShellTitleNew(base);
    if (last == 'edit') return l.coreShellTitleEdit(base);
    return base;
  }
  return 'Hanio';
}

/// Asistan sirkete acik mi (API bayragi). Kapaliyken kabuk eskisi gibidir.
bool _assistantOn(BuildContext context) =>
    context.select((AuthCubit c) => c.state.user?.assistantEnabled ?? false);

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
    final assistant = _assistantOn(context);
    final inset = showHub
        ? (assistant ? HubInset.assistantHubHeight : HubInset.hubHeight) +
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
                  child: Center(
                      child:
                          assistant ? _assistantHub(context) : _hub(context)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  /// Asistan acikken hub: hareketli asistan + menu (Anasayfa menunun icinde).
  Widget _assistantHub(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    return Material(
      color: p.primary,
      borderRadius: BorderRadius.circular(999),
      elevation: 8,
      shadowColor: Colors.black45,
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Tooltip(
            message: l.assistantTitle,
            excludeFromSemantics: true,
            child: Semantics(
              button: true,
              child: InkWell(
                key: const ValueKey('hub-assistant'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => _go(AssistantRoutes.chat),
                child: const SizedBox(
                    width: 72,
                    height: 56,
                    child: Center(child: AssistantIcon(onBand: true))),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Tooltip(
            message: l.coreShellMenu,
            excludeFromSemantics: true,
            child: Semantics(
              button: true,
              child: Material(
                color: p.onPrimary.withValues(alpha: 0.18),
                shape: const CircleBorder(),
                child: InkWell(
                  key: const ValueKey('hub-menu'),
                  customBorder: const CircleBorder(),
                  onTap: () => _openMenu(context),
                  child: SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(Icons.grid_view_rounded,
                          color: p.onPrimary,
                          size: 23,
                          semanticLabel: l.coreShellMenu)),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _hub(BuildContext context) {
    final band = context.palette.primary;
    final l = context.l10n;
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 8, 14, 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.home_outlined, color: Colors.white, size: 18),
                const SizedBox(width: 9),
                Text(l.coreShellHome,
                    style: context.type.button.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w700)),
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
              child: Tooltip(
                message: l.coreShellMenu,
                child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.grid_view_rounded,
                        color: Colors.white,
                        size: 20,
                        semanticLabel: l.coreShellMenu)),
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

  static List<(IconData, String, String)> _quick(AppLocalizations l) => [
        (Icons.location_on_outlined, l.coreQuickVisit, VisitRoutes.create),
        (
          Icons.account_balance_wallet_outlined,
          l.coreQuickPayment,
          PaymentRoutes.create
        ),
        (
          Icons.event_note_outlined,
          l.coreQuickCollections,
          PaymentRoutes.collections
        ),
        (
          Icons.receipt_outlined,
          l.coreQuickExpense,
          PaymentRoutes.createExpense
        ),
        (Icons.person_add_alt_1_outlined, l.coreQuickLead, LeadRoutes.create),
        (Icons.receipt_long_outlined, l.coreQuickOffer, OrderRoutes.create),
        (
          Icons.assignment_return_outlined,
          l.coreQuickReturn,
          ReturnRoutes.create
        ),
        (Icons.swap_horiz, l.coreQuickExchange, ReturnRoutes.exchange),
        (Icons.qr_code_scanner, l.coreQuickScan, ReturnRoutes.scan),
        (
          Icons.move_to_inbox_outlined,
          l.coreQuickStockReceipt,
          StockRoutes.receiptCreate
        ),
        (
          Icons.event_busy_outlined,
          l.coreQuickExpiring,
          StockRoutes.expiringAll
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.palette;
    final user = context.select((AuthCubit c) => c.state.user);
    final l = context.l10n;

    // Ikon arka plani yok — sade, primary renkli ikon.
    Widget chip(IconData icon) => Icon(icon, color: p.primary, size: 24);

    Widget sectionLabel(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Text(t.toUpperCase(),
              style: context.type.caption.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: scheme.outline)),
        );

    final mods = <(IconData, String, String)>[
      (Icons.home_outlined, l.coreShellHome, HomeRoutes.home),
      (
        Icons.calendar_month_outlined,
        l.coreShellCalendar,
        CalendarRoutes.calendar
      ),
      (Icons.history, l.coreShellActivity, ActivityRoutes.list),
      for (final c in kModuleConfigs) (c.icon, moduleTitle(l, c), c.route),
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
                              style: context.type.title
                                  .copyWith(fontWeight: FontWeight.w800)),
                          Text(l.coreShellRole(user?.role ?? '-'),
                              style: context.type.label
                                  .copyWith(color: scheme.outline)),
                        ])),
                    Icon(Icons.chevron_right, color: scheme.outline),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 20),
            sectionLabel(l.coreShellQuickActions),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 3.6,
              children: [
                for (final q in _quick(l))
                  _tileBtn(context, () => onGo(q.$3), chip(q.$1), q.$2),
              ],
            ),
            const SizedBox(height: 20),
            sectionLabel(l.coreShellModules),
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
                    style: context.type.bodySm
                        .copyWith(fontWeight: FontWeight.w700),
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
                style:
                    context.type.caption.copyWith(fontWeight: FontWeight.w700)),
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
    final l = context.l10n;

    final items = <(IconData, String, String)>[
      (Icons.dashboard_outlined, l.coreShellOverview, HomeRoutes.home),
      (
        Icons.calendar_month_outlined,
        l.coreShellCalendar,
        CalendarRoutes.calendar
      ),
      (Icons.history, l.coreShellActivity, ActivityRoutes.list),
      for (final c in kModuleConfigs) (c.icon, moduleTitle(l, c), c.route),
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
                    style: context.type.bodySm.copyWith(
                        color: Colors.white.withValues(alpha: sel ? 1 : 0.82),
                        fontWeight: FontWeight.w700)),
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
        Text('Hanio',
            style: context.type.headline.copyWith(
                color: Colors.white,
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
        if (_assistantOn(context))
          Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: l.assistantTitle,
                excludeFromSemantics: true,
                child: Semantics(
                  button: true,
                  child: Material(
                    color: Colors.white.withValues(
                        alpha: _isSelected(AssistantRoutes.chat) ? 0.24 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: const ValueKey('band-assistant'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        if (!await UnsavedChangesGuard.allowLeave(context)) {
                          return;
                        }
                        if (context.mounted) context.goAssistant();
                      },
                      child: const SizedBox(
                          width: 48,
                          height: 42,
                          child: Center(
                              child: AssistantIcon(size: 32, onBand: true))),
                    ),
                  ),
                ),
              )),
        iconBtn(Icons.search, l.coreShellSearchShortcut,
            () => showGlobalSearch(context)),
        _BellBadge(
            child: iconBtn(Icons.notifications_outlined,
                l.coreShellNotifications, () => context.goNotifications())),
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
                        style: context.type.body.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w800))),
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
