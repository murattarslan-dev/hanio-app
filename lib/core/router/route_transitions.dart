import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// Modullerin ortak kullandigi fade sayfa gecisi.
/// Her modul kendi rota agacini bu yardimciyla kurar; boylece gecis mantigi
/// tek yerde durur ve app_router modul-ici sayfalari bilmek zorunda kalmaz.
CustomTransitionPage<void> fadePage(GoRouterState state, Widget child,
    {String? key}) {
  return CustomTransitionPage<void>(
    key: key != null ? ValueKey(key) : state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}
