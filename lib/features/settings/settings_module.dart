import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import '../auth/presentation/pages/sessions_page.dart';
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
    ];

extension SettingsNav on BuildContext {
  void goSettings() => go(SettingsRoutes.settings);
  void goTeam() => go(SettingsRoutes.team);
  void goSessions() => go(SettingsRoutes.sessions);
  void goPrivacyNotice() => go(SettingsRoutes.privacyNotice);
}
