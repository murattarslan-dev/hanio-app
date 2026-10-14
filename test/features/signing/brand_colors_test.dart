import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/signing/logic/brand_colors.dart';

void main() {
  test('koyu renk: beyaz yazi, renkli baslik', () {
    final b = BrandColors.of(0xFF0F766E);
    expect(b.accent, const Color(0xFF0F766E));
    expect(b.onAccent, const Color(0xFFFFFFFF));
    expect(b.ink, const Color(0xFF0F766E));
  });

  test('acik renk: koyu yazi, gri baslik (okunurluk)', () {
    final b = BrandColors.of(0xFFFACC15);
    expect(b.onAccent, const Color(0xFF111827));
    expect(b.ink, const Color(0xFF374151));
  });

  test('alfa kanali yok sayilir', () {
    expect(BrandColors.of(0x001D4ED8).accent, const Color(0xFF1D4ED8));
  });
}
