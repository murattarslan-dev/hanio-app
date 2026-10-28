import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/route_transitions.dart';
import 'presentation/pages/onboarding_page.dart';

/// Onboarding modülünün dış yüzü.
/// Onboarding path'leri YALNIZCA burada tanımlı.
class OnboardingRoutes {
  OnboardingRoutes._();
  static const main = '/onboarding';
}

/// Onboarding rotaları (app_shell dışında, splash'dan erişilebilir).
List<RouteBase> onboardingRoutes() => [
      GoRoute(
        path: OnboardingRoutes.main,
        pageBuilder: (_, s) =>
            fadePage(s, const OnboardingPage(), key: 'onboarding'),
      ),
    ];

extension OnboardingNav on BuildContext {
  void goOnboarding() => go(OnboardingRoutes.main);
}
