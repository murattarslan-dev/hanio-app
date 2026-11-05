import '../../../l10n/l10n.dart';

/// Saate gore selamlama: 05-12 "Günaydın", 12-18 "İyi günler",
/// 18-22 "İyi akşamlar", gece "İyi geceler".
String greetingFor(DateTime now) {
  final h = now.hour;
  final l = l10nCurrent;
  if (h >= 5 && h < 12) return l.dashboardGreetingMorning;
  if (h >= 12 && h < 18) return l.dashboardGreetingDay;
  if (h >= 18 && h < 22) return l.dashboardGreetingEvening;
  return l.dashboardGreetingNight;
}
