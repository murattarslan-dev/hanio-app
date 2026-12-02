/// [dateTime]: gun + saat (yerel). API'ye UTC ISO gonderilir; saat secilmezse
/// gun 00:00 olarak kaydedilir (saatsiz).
enum FieldType {
  text,
  multiline,
  number,
  email,
  phone,
  select,
  toggle,
  date,
  dateTime,
  location
}

/// Metadata tabanli form alani tanimi.
class FieldDef {
  const FieldDef(
    this.key, {
    this.label,
    this.type = FieldType.text,
    this.required = false,
    this.options,
    this.optionLabels,
    this.defaultBool = false,
    this.latKey = 'lat',
    this.lngKey = 'lng',
    this.group,
    this.half = false,
    this.max,
    this.notBefore,
  });

  final String key;

  /// Kayit disi modul icin etiket (kayitli modullerde bos). Ekranda her zaman
  /// `fieldLabel(l, config, field)` (config/module_registry.dart) kullanilir;
  /// kayitli modulun etiketi config.arb'den gelir.
  final String? label;
  final FieldType type;
  final bool required;
  final List<String>? options; // select icin (API degerleri)
  /// Secenegin kullaniciya gosterilen etiketi; yoksa deger aynen gosterilir.
  final Map<String, String>? optionLabels;
  final bool defaultBool; // toggle icin varsayilan
  final String latKey; // location icin enlem anahtari
  final String lngKey; // location icin boylam anahtari
  /// Form bolum kimligi (`fieldGroupLabel` ile etiketlenir); null ise "Genel".
  final String? group;
  final bool half; // genis ekranda iki alani yan yana koy

  /// number icin ust sinir (orn. olasilik 100); null ise sinir yok.
  final num? max;

  /// dateTime icin: bu alan, anahtari verilen dateTime alanindan once olamaz
  /// (ornek: gorevde bitis `due_date`, baslangic `start_at`'tan once olamaz).
  final String? notBefore;
}
