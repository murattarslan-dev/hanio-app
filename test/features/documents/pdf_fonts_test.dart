import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

/// PDF yazi tipleri pakete gomulu (cevrimdisi uretim) ve Turkce harfleri
/// icermeli; alt kume daraltilirken harf dusurulmesin.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final name in ['NotoSans-Regular', 'NotoSans-Bold']) {
    test('$name Turkce harfleri icerir', () async {
      final data = await rootBundle.load('assets/fonts/$name.ttf');
      final ttf = TtfParser(data);
      for (final ch in 'çğıöşüÇĞİÖŞÜ€·…—'.runes) {
        expect(ttf.charToGlyphIndexMap.containsKey(ch), isTrue,
            reason: '$name: ${String.fromCharCode(ch)} eksik');
      }
    });
  }
}
