import 'dart:ui' show Color;

/// Musterinin imza sayfasinda sirketin belge (PDF) sablonu rengi. Mailler de
/// ayni kuralla renklenir (hanio-api shared.BrandFromHex).
class BrandColors {
  const BrandColors._(this.accent, this.onAccent, this.ink, this.tint);

  /// [argb]: PdfTemplate.accentArgb. Cok acik renklerde yazi koyu, baslik gri olur.
  factory BrandColors.of(int argb) {
    final accent = Color(argb | 0xFF000000);
    final light = accent.computeLuminance() > 0.45;
    return BrandColors._(
      accent,
      light ? const Color(0xFF111827) : const Color(0xFFFFFFFF),
      light ? const Color(0xFF374151) : accent,
      accent.withValues(alpha: .12),
    );
  }

  final Color accent; // buton, serit, odak
  final Color onAccent; // buton yazisi
  final Color ink; // acik zeminde renkli yazi/ikon
  final Color tint; // acik vurgu zemini
}
