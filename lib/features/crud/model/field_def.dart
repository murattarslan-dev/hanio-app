enum FieldType { text, multiline, number, email, phone, select, toggle, date, location }

/// Metadata tabanli form alani tanimi.
class FieldDef {
  const FieldDef(
    this.key,
    this.label, {
    this.type = FieldType.text,
    this.required = false,
    this.options,
    this.defaultBool = false,
    this.latKey = 'lat',
    this.lngKey = 'lng',
    this.group,
    this.half = false,
  });

  final String key;
  final String label;
  final FieldType type;
  final bool required;
  final List<String>? options; // select icin
  final bool defaultBool; // toggle icin varsayilan
  final String latKey; // location icin enlem anahtari
  final String lngKey; // location icin boylam anahtari
  final String? group; // form bolum basligi (null ise "Genel")
  final bool half; // genis ekranda iki alani yan yana koy
}
