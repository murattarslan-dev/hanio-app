/// ARB parca birlestirme kurali (tool/l10n_merge.dart ve testi kullanir).
///
/// - Her parca dosyasinin adi bir onektir (ornek `orders.arb` -> `orders...`);
///   parcadaki her anahtar bu onekle baslamali (cakisma olmasin). `common`
///   parcasi ortak metinler icindir (onek `common`).
/// - `@anahtar` meta girdileri anahtarla birlikte tasinir.
/// - Sonuc anahtara gore siralidir; basta `@@locale: tr`.
library;

Map<String, dynamic> mergeArbParts(Map<String, Map<String, dynamic>> parts) {
  final out = <String, dynamic>{};
  final owner = <String, String>{};
  final names = parts.keys.toList()..sort();
  for (final name in names) {
    final prefix = _camel(name);
    parts[name]!.forEach((k, v) {
      if (k.startsWith('@@')) return;
      final key = k.startsWith('@') ? k.substring(1) : k;
      if (!key.startsWith(prefix)) {
        throw FormatException(
            '$name.arb: "$key" anahtari "$prefix" ile baslamali');
      }
      if (!k.startsWith('@')) {
        final prev = owner[key];
        if (prev != null) {
          throw FormatException('"$key" hem $prev hem $name parcasinda');
        }
        owner[key] = name;
      }
      out[k] = v;
    });
  }
  final keys = out.keys.toList()
    ..sort((a, b) {
      final ka = a.startsWith('@') ? a.substring(1) : a;
      final kb = b.startsWith('@') ? b.substring(1) : b;
      final c = ka.compareTo(kb);
      if (c != 0) return c;
      return a.startsWith('@') ? 1 : -1; // anahtar once, meta sonra
    });
  return {
    '@@locale': 'tr',
    for (final k in keys) k: out[k],
  };
}

/// Dosya adindan onek: `stock_receipts` -> `stockReceipts`.
String _camel(String s) {
  final parts = s.split(RegExp(r'[_\-]'));
  return parts.first +
      parts
          .skip(1)
          .map((p) => p.isEmpty ? '' : p[0].toUpperCase() + p.substring(1))
          .join();
}
