import '../../../l10n/l10n.dart';
import '../data/calendar_event.dart';

/// Ay adi (1 = Ocak). Takvim ve anasayfa ust bandi kullanir.
String monthName(AppLocalizations l, int month) => switch (month) {
      1 => l.calendarMonthJanuary,
      2 => l.calendarMonthFebruary,
      3 => l.calendarMonthMarch,
      4 => l.calendarMonthApril,
      5 => l.calendarMonthMay,
      6 => l.calendarMonthJune,
      7 => l.calendarMonthJuly,
      8 => l.calendarMonthAugust,
      9 => l.calendarMonthSeptember,
      10 => l.calendarMonthOctober,
      11 => l.calendarMonthNovember,
      _ => l.calendarMonthDecember,
    };

/// Kisa ay adi (1 = Oca): "15 Eki" gibi kisa tarihler.
String monthShort(AppLocalizations l, int month) =>
    l.calendarMonthShort('$month');

/// Gun adi (DateTime.weekday: 1 = Pazartesi).
String weekdayName(AppLocalizations l, int weekday) => switch (weekday) {
      1 => l.calendarWeekdayMonday,
      2 => l.calendarWeekdayTuesday,
      3 => l.calendarWeekdayWednesday,
      4 => l.calendarWeekdayThursday,
      5 => l.calendarWeekdayFriday,
      6 => l.calendarWeekdaySaturday,
      _ => l.calendarWeekdaySunday,
    };

/// Kisa gun adi (DateTime.weekday: 1 = Pzt).
String weekdayShort(AppLocalizations l, int weekday) => switch (weekday) {
      1 => l.calendarWeekdayShortMonday,
      2 => l.calendarWeekdayShortTuesday,
      3 => l.calendarWeekdayShortWednesday,
      4 => l.calendarWeekdayShortThursday,
      5 => l.calendarWeekdayShortFriday,
      6 => l.calendarWeekdayShortSaturday,
      _ => l.calendarWeekdayShortSunday,
    };

/// Takvim olay turunun etiketi (filtre cipleri, satir alt yazisi).
String eventTypeLabel(AppLocalizations l, CalendarEventType t) => switch (t) {
      CalendarEventType.visit => l.calendarTypeVisit,
      CalendarEventType.task => l.calendarTypeTask,
      CalendarEventType.receivable => l.calendarTypeReceivable,
      CalendarEventType.payable => l.calendarTypePayable,
      CalendarEventType.check => l.calendarTypeCheck,
      CalendarEventType.note => l.calendarTypeNote,
      CalendarEventType.pos => l.calendarTypePos,
      CalendarEventType.forecast => l.calendarTypeForecast,
    };
