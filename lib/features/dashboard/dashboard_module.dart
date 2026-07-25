import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/pages/home_page.dart';

/// Home/dashboard modulunun disa actigi TEK yuzey.
/// Home rota agacinin tepesindedir; tum modul rotalari onun ALTINA (children)
/// eklenir.
class HomeRoutes {
  HomeRoutes._();
  static const home = '/home';
}

/// /home dugumunu, altina eklenecek modul rotalariyla birlikte kurar.
RouteBase homeRoute(List<RouteBase> children) => GoRoute(
      path: HomeRoutes.home,
      pageBuilder: (_, s) => fadePage(s, const HomePage()),
      routes: children,
    );

extension HomeNav on BuildContext {
  void goHome() => this.go(HomeRoutes.home);
}
