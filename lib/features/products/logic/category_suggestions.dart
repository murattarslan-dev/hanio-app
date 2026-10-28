/// Kategori alaninda otomatik tamamlama onerileri.
///
/// Amac: ayni kategorinin "Abutment", "abutment", " Abutment " gibi farkli
/// yazimlarla cogalmasini onlemek. Kullanici ilk harfleri yazinca sirketin
/// mevcut kategorileri (API `/products/facets`) icinden eslesenler onerilir.
library;

/// Turkce'ye uygun kucuk harf: `I` -> `i` yerine `ı`, `İ` -> `i`.
/// Dart'in `toLowerCase`'i `İ`yi `i` + birlesik nokta yapar; o yuzden once
/// bu iki harf elle cevrilir.
String foldTr(String s) =>
    s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase().trim();

/// [query] icin [categories] icinden en fazla [limit] oneri.
///
/// - Bos/bosluk sorgu: tum kategoriler (siraya dokunulmaz).
/// - Once sorguyla BASLAYANLAR, sonra icinde GECENLER; her grup kendi icinde
///   verilen sirayi korur.
/// - Karsilastirma buyuk/kucuk harf ve Turkce I/İ duyarsizdir.
/// - Ayni kategori (kirpilmis, harf duyarsiz) listede birden fazla gecse de
///   oneride bir kez gorunur; ilk gorulen yazim kalir.
List<String> categorySuggestions(
  Iterable<String> categories,
  String query, {
  int limit = 8,
}) {
  final q = foldTr(query);
  final seen = <String>{};
  final starts = <String>[];
  final contains = <String>[];
  for (final raw in categories) {
    final c = raw.trim();
    if (c.isEmpty) continue;
    final f = foldTr(c);
    if (!seen.add(f)) continue;
    if (q.isEmpty || f.startsWith(q)) {
      starts.add(c);
    } else if (f.contains(q)) {
      contains.add(c);
    }
  }
  return [...starts, ...contains].take(limit).toList(growable: false);
}

/// Yazilan metinle (kirpilmis, harf duyarsiz) birebir ayni olan mevcut
/// kategori; yoksa null. Oneri listesinde tek sonuc kullanicinin yazdiginin
/// aynisiysa gizlemek icin kullanilir.
String? matchingCategory(Iterable<String> categories, String query) {
  final q = foldTr(query);
  if (q.isEmpty) return null;
  for (final c in categories) {
    if (foldTr(c) == q) return c.trim();
  }
  return null;
}
