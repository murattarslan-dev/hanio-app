import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';

/// Ekranlarin mobil kabuk appbar'ina ekledigi eylemler (orn. liste ekraninin
/// "Ekle" dugmesi). Ekranlar AppBar tasimaz; eylemlerini buraya kaydeder,
/// kabuk yalniz GECERLI konumun eylemlerini cizer.
///
/// Konuma gore tutulur: nested rotada liste ekrani detay acikken de agacta
/// kalir; eylemleri detayin appbar'inda gorunmesin diye konum eslesmesi sart.
class ShellActions extends ChangeNotifier {
  final Map<String, ({Object owner, List<Widget> Function() build})> _byPath =
      {};

  bool _pending = false;
  bool _disposed = false;

  void register(String path, Object owner, List<Widget> Function() build) {
    _byPath[path] = (owner: owner, build: build);
    _notifyLater();
  }

  void unregister(String path, Object owner) {
    if (_byPath[path]?.owner != owner) return;
    _byPath.remove(path);
    _notifyLater();
  }

  /// Kayit/silme sayfa kurulurken ya da kapanirken (agac kilitliyken) olur;
  /// kabugu o an yeniden cizdirmek hata verir. Bildirim kare sonuna ertelenir.
  void _notifyLater() {
    if (_pending) return;
    _pending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!_disposed) notifyListeners();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  List<Widget> actionsFor(String path) => _byPath[path]?.build() ?? const [];
}

/// Kabugun sagladigi [ShellActions]. Ekranlar yalniz kayit yapar; degisimi
/// kabuk dinler (ekranlarin yeniden cizilmesine gerek yok).
class ShellActionsScope extends InheritedWidget {
  const ShellActionsScope(
      {super.key, required this.actions, required super.child});

  final ShellActions actions;

  static ShellActions? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellActionsScope>()?.actions;

  @override
  bool updateShouldNotify(ShellActionsScope oldWidget) =>
      oldWidget.actions != actions;
}

/// [child] ekraninin konumu icin kabuk appbar'ina [actions] ekler.
/// Kabuk disinda (test, genis ekran) yalniz [child] cizilir.
class ShellAppBarActions extends StatefulWidget {
  const ShellAppBarActions(
      {super.key, required this.actions, required this.child});

  final List<Widget> Function() actions;
  final Widget child;

  @override
  State<ShellAppBarActions> createState() => _ShellAppBarActionsState();
}

class _ShellAppBarActionsState extends State<ShellAppBarActions> {
  ShellActions? _registry;
  String? _path;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final registry = ShellActionsScope.maybeOf(context);
    String? path;
    try {
      path = GoRouterState.of(context).matchedLocation;
    } catch (_) {
      path = null; // GoRouter disinda
    }
    if (registry == _registry && path == _path) return;
    _unregister();
    _registry = registry;
    _path = path;
    if (registry != null && path != null) {
      registry.register(path, this, () => widget.actions());
    }
  }

  void _unregister() {
    final r = _registry, p = _path;
    if (r != null && p != null) r.unregister(p, this);
  }

  @override
  void dispose() {
    _unregister();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Liste ekranlarinin standart "Ekle" eylemi (eski FAB).
class ShellAddAction extends StatelessWidget {
  const ShellAddAction(
      {super.key,
      required this.onPressed,
      this.tooltip = 'Ekle',
      this.icon = Icons.add});

  final VoidCallback onPressed;
  final String tooltip;
  final IconData icon;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon),
      );
}

/// Hub (Anasayfa + menu) yalniz ana sayfada ve modullerin liste
/// ekranlarinda gorunur; detay ve formlarda gizlidir.
bool shellShowsHub(String path) {
  if (path == '/home') return true;
  const lists = {
    '/home/calendar',
    '/home/m/payments/checks',
    '/home/m/payments/cash-accounts',
    '/home/m/payments/collections',
    '/home/m/payments/insights',
    '/home/stock-movements',
    '/home/notifications',
  };
  if (lists.contains(path)) return true;
  final parts = path.split('/').where((s) => s.isNotEmpty).toList();
  return parts.length == 3 && parts[0] == 'home' && parts[1] == 'm';
}
