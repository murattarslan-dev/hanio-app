/// Saate gore selamlama: 05-12 "Günaydın", 12-18 "İyi günler",
/// 18-22 "İyi akşamlar", gece "İyi geceler".
String greetingFor(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) return 'Günaydın';
  if (h >= 12 && h < 18) return 'İyi günler';
  if (h >= 18 && h < 22) return 'İyi akşamlar';
  return 'İyi geceler';
}
