import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Nested go_router mimarisinde liste/detay sayfalari, ustlerine acilan
/// detay/form kapatilip TEKRAR gorunur olduklarinda kendilerini yenileyebilsin
/// diye kullanilan hafif mekanizma.
///
/// NEDEN gerekli: Rota agaci /home altinda nested oldugundan liste sayfasi
/// detay/form'un PARENT'idir. `context.go(...)` ile detaya gidilip geri
/// donuldugunde Shell'in Navigator'i liste sayfasini stack'te CANLI tutar;
/// `BlocProvider(create:)` yeniden calismaz, cubit ilk yuklenen veriyle kalir.
/// Bu yuzden liste "bayat" gorunur. Bu mekanizma, ustteki sayfa kapaninca
/// listeye haber verir ve cubit.load() cagirilir.
///
/// Neden built-in [RouteObserver] degil: O yalnizca didPush/didPop dinler.
/// go_router'in declarative `context.go` ile stack kisaltmasi bazen didRemove
/// veya didReplace olarak gelir; bu observer ucunu de ele alir.
class PageRevealObserver extends NavigatorObserver {
  final Map<Route<dynamic>, VoidCallback> _listeners = {};

  /// [route] uzerindeki sayfa kapatilip [route] yeniden gorunur olunca
  /// [onReveal] cagirilir.
  void subscribe(Route<dynamic> route, VoidCallback onReveal) {
    _listeners[route] = onReveal;
  }

  void unsubscribe(Route<dynamic> route) {
    _listeners.remove(route);
  }

  void _reveal(Route<dynamic>? revealed) {
    if (revealed == null) return;
    _listeners[revealed]?.call();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _reveal(previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _reveal(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _reveal(newRoute);
}

/// Shell Navigator'ina takilan tekil observer. app_router.dart icinde
/// `ShellRoute(observers: [appRevealObserver], ...)` ile baglanir.
final PageRevealObserver appRevealObserver = PageRevealObserver();

/// Liste/detay sayfasinin `BlocProvider`'inin ALTINA konur. Ustteki sayfa
/// (detay/form) kapatilip bu sayfa yeniden gorunur oldugunda [onReappear]
/// cagirilir. Tipik kullanim:
///
/// ```dart
/// BlocProvider(
///   create: (_) => XListCubit(XRepository()),
///   child: RouteReloadListener(
///     onReappear: (ctx) => ctx.read<XListCubit>().load(),
///     child: ...,
///   ),
/// )
/// ```
///
/// [onReappear] bu widget'in context'iyle cagirilir; context BlocProvider'in
/// ALTINDA oldugundan `ctx.read<XCubit>()` cozulur.
class RouteReloadListener extends StatefulWidget {
  const RouteReloadListener(
      {super.key, required this.onReappear, required this.child});

  /// Ustteki sayfa kapaninca cagirilir. Bir [Future] dondururse (tipik:
  /// `ctx.read<XCubit>().load()`), tamamlanana kadar sayfanin ustunde ince bir
  /// ilerleme cubugu gosterilir — arka plan yenilemesi GORUNUR olsun diye
  /// (eldeki kayitlar korundugu icin normalde spinner cikmaz, kullanici
  /// "yenilenmedi" sanardi).
  final FutureOr<void> Function(BuildContext context) onReappear;
  final Widget child;

  @override
  State<RouteReloadListener> createState() => _RouteReloadListenerState();
}

class _RouteReloadListenerState extends State<RouteReloadListener>
    with RouteReloadStateMixin {
  bool _refreshing = false;

  @override
  void onRouteReappear() {
    final result = widget.onReappear(context);
    if (result is! Future) return;
    if (mounted) setState(() => _refreshing = true);
    result.whenComplete(() {
      if (mounted) setState(() => _refreshing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      widget.child,
      if (_refreshing)
        const Positioned(top: 0, left: 0, right: 0, child: _TopRefreshBar()),
    ]);
  }
}

/// Sayfanin en ustunde gorunen ince yenileme cubugu. Teal header uzerinde de
/// gorunsun diye accent (amber) renkli; zemini saydam.
class _TopRefreshBar extends StatelessWidget {
  const _TopRefreshBar();

  @override
  Widget build(BuildContext context) {
    return LinearProgressIndicator(
      minHeight: 3,
      backgroundColor: Colors.transparent,
      color: context.palette.accent,
    );
  }
}

/// Kendi durumunu cubit yerine dogrudan State icinde tutan sayfalar (initState'te
/// `_load()` cagiran StatefulWidget'lar) icin. State'e karistir ve
/// [onRouteReappear] icinde `_load()` cagir:
///
/// ```dart
/// class _FooPageState extends State<FooPage> with RouteReloadStateMixin {
///   @override
///   void onRouteReappear() => _load();
/// }
/// ```
mixin RouteReloadStateMixin<T extends StatefulWidget> on State<T> {
  ModalRoute<dynamic>? _revealRoute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _revealRoute) {
      if (_revealRoute != null) appRevealObserver.unsubscribe(_revealRoute!);
      _revealRoute = route;
      if (route != null) appRevealObserver.subscribe(route, _onReveal);
    }
  }

  void _onReveal() {
    if (mounted) onRouteReappear();
  }

  @override
  void dispose() {
    if (_revealRoute != null) appRevealObserver.unsubscribe(_revealRoute!);
    super.dispose();
  }

  /// Ustteki sayfa kapatilip bu sayfa yeniden gorunur olunca cagirilir.
  void onRouteReappear();
}
