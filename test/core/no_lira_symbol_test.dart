import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Uygulamanin yazi tipi (Figtree) TL simgesini icermez; mobilde kutu olarak
/// gorunur. Tutarlar her yerde para birimi koduyla yazilir ("1.250 TRY").
void main() {
  test('lib altinda TL simgesi kullanilmaz', () {
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('₺')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty, reason: 'TL simgesi yerine "TRY" yaz: $hits');
  });
}
