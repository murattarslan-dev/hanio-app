import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import '../auth/presentation/pages/sessions_page.dart';
import 'presentation/settings_page.dart';
import 'presentation/team_page.dart';
import 'presentation/legal_page.dart';

/// Ayarlar/hesap modulunun disa actigi TEK yuzey (ekip, sozlesmeler, oturumlar).
class SettingsRoutes {
  SettingsRoutes._();
  static const settings = '/home/settings';
  static const team = '/home/team';
  static const sessions = '/home/sessions';
  static String legal(String doc) => '/home/legal/$doc';
}

List<RouteBase> settingsRoutes() => [
      GoRoute(
        path: 'settings',
        pageBuilder: (_, s) => fadePage(s, const SettingsPage(), key: 'settings'),
      ),
      GoRoute(
        path: 'team',
        pageBuilder: (_, s) => fadePage(s, const TeamPage(), key: 'team'),
      ),
      GoRoute(
        path: 'legal/:doc',
        pageBuilder: (_, s) => fadePage(s, LegalPage(doc: s.pathParameters['doc'] ?? 'privacy'),
            key: 'legal-${s.pathParameters['doc']}'),
      ),
      GoRoute(
        path: 'sessions',
        pageBuilder: (_, s) => fadePage(s, const SessionsPage()),
      ),
    ];

extension SettingsNav on BuildContext {
  void goSettings() => this.go(SettingsRoutes.settings);
  void goTeam() => this.go(SettingsRoutes.team);
  void goSessions() => this.go(SettingsRoutes.sessions);
  void goLegal(String doc) => this.go(SettingsRoutes.legal(doc));
}
