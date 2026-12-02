import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import '../auth/presentation/pages/sessions_page.dart';
import 'presentation/credits_page.dart';
import 'presentation/privacy_notice_page.dart';
import 'presentation/settings_page.dart';
import 'presentation/team_page.dart';

/// Ayarlar/hesap modulunun disa actigi TEK yuzey (ekip, sozlesmeler, oturumlar).
class SettingsRoutes {
  SettingsRoutes._();
  static const settings = '/home/settings';
  static const team = '/home/team';
  static const sessions = '/home/sessions';
  static const privacyNotice = '/home/privacy-notice';

  /// Teklif hakki + hak paketi satin alma (API bildirimi `credits.low` buraya).
  static const credits = '/home/credits';
}

List<RouteBase> settingsRoutes() => [
      GoRoute(
        path: 'settings',
        pageBuilder: (_, s) =>
            fadePage(s, const SettingsPage(), key: 'settings'),
      ),
      GoRoute(
        path: 'team',
        pageBuilder: (_, s) => fadePage(s, const TeamPage(), key: 'team'),
      ),
      GoRoute(
        path: 'sessions',
        pageBuilder: (_, s) => fadePage(s, const SessionsPage()),
      ),
      GoRoute(
        path: 'privacy-notice',
        pageBuilder: (_, s) =>
            fadePage(s, const PrivacyNoticePage(), key: 'privacy-notice'),
      ),
      GoRoute(
        path: 'credits',
        pageBuilder: (_, s) => fadePage(s, const CreditsPage(), key: 'credits'),
      ),
    ];

extension SettingsNav on BuildContext {
  void goSettings() => go(SettingsRoutes.settings);
  void goTeam() => go(SettingsRoutes.team);
  void goSessions() => go(SettingsRoutes.sessions);
  void goPrivacyNotice() => go(SettingsRoutes.privacyNotice);

  // Ayarlar sayfasindan acilan alt sayfalar: rota yollari /home altinda
  // kardes oldugu icin go ile acilinca kabuk geri oku Ana sayfaya donerdi.
  // push ile acilir; geri Ayarlar'a doner.
  void pushTeam() => push(SettingsRoutes.team);
  void pushSessions() => push(SettingsRoutes.sessions);
  void pushPrivacyNotice() => push(SettingsRoutes.privacyNotice);
  Future<void> pushCredits() => push<void>(SettingsRoutes.credits);
  void goCredits() => go(SettingsRoutes.credits);
}
