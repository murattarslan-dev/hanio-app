/// Ad soyaddan bas harfler ("Ayse Kaya" -> "AK"). Kabuk (app_shell,
/// app_sidebar) ve anasayfa ust bandi kullanir.
String initialsOf(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  return name
      .trim()
      .split(RegExp(r'\s+'))
      .map((e) => e[0])
      .take(2)
      .join()
      .toUpperCase();
}
