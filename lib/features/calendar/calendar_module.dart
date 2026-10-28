import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'data/calendar_event.dart';
import 'presentation/calendar_page.dart';

/// Takvim modulunun disa actigi TEK yuzey.
class CalendarRoutes {
  CalendarRoutes._();
  static const calendar = '/home/calendar';

  /// Belirli bir gun secili acilir (anasayfa haftalik kartindan).
  static String day(DateTime d) => '$calendar?d=${ymd(d)}';
}

List<RouteBase> calendarRoutes() => [
      GoRoute(
        path: 'calendar',
        pageBuilder: (_, s) {
          final d = DateTime.tryParse(s.uri.queryParameters['d'] ?? '');
          return fadePage(s, CalendarPage(initialDay: d),
              key: 'calendar-${s.uri.queryParameters['d'] ?? ''}');
        },
      ),
    ];

extension CalendarNav on BuildContext {
  void goCalendar() => go(CalendarRoutes.calendar);
  void goCalendarDay(DateTime d) => go(CalendarRoutes.day(d));
}
