enum FieldType { text, multiline, number, email, phone, select, toggle }

/// Metadata tabanli form alani tanimi.
class FieldDef {
  const FieldDef(
    this.key,
    this.label, {
    this.type = FieldType.text,
    this.required = false,
    this.options,
    this.defaultBool = false,
  });

  final String key;
  final String label;
  final FieldType type;
  final bool required;
  final List<String>? options; // select icin
  final bool defaultBool; // toggle icin varsayilan
}
