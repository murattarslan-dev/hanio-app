import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// TEK marka paleti. Uygulamadaki tüm ekranlar sadece bunu kullanır.
/// Erişim: `context.palette` (veya `Theme.of(context).extension<AppPalette>()`).
///
/// - primary        : teal
/// - primaryVariant : biraz daha açık teal
/// - accent         : amber
/// - background     : açık temada beyaza çalan kremsi amber (saman kağıdı),
///                    koyu temada siyaha çalan koyu gri
/// - surface        : kart yüzeyi
/// - primaryTint    : açık teal çip/rozet zemini
/// - danger/dangerBg: kırmızı (sil/uyarı) + zemini
/// - shadowSm/Md    : kart gölgeleri
/// Ek token'lar (tasarım prototipiyle birebir):
/// - primaryInk    : koyu teal — tint zemin üstünde güçlü metin/ikon (teal-ink)
/// - accentInk     : koyu amber — amber zemin üstünde metin (amber-ink)
/// - accentBg      : amber rozet/uyarı zemini (amber-bg)
/// - ink2          : ikincil metin (ink-2)
/// - ink3          : üçüncül metin / placeholder (ink-3)
/// - line / line2  : ince ayraç ve kenarlıklar
/// - surfaceAlt    : input dolgusu / ikincil kutucuk zemini (surface-2)
/// - surfaceAlt2   : daha koyu ikincil zemin (surface-3)
/// - bar / bar2    : grafik çubuk renkleri (açık→orta teal)
/// - chartSeries   : çok serili grafiklerin kategorik renkleri (sabit sıra,
///                   döngüye girmez; açık/koyu tema için ayrı doğrulanmış adımlar)
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.primaryVariant,
    required this.primaryInk,
    required this.accent,
    required this.accentInk,
    required this.accentBg,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceAlt2,
    required this.onPrimary,
    required this.onSurface,
    required this.ink2,
    required this.ink3,
    required this.line,
    required this.line2,
    required this.primaryTint,
    required this.danger,
    required this.dangerBg,
    required this.bar,
    required this.bar2,
    required this.chartSeries,
    required this.shadowSm,
    required this.shadowMd,
  });

  final Color primary;
  final Color primaryVariant;
  final Color primaryInk;
  final Color accent;
  final Color accentInk;
  final Color accentBg;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceAlt2;
  final Color onPrimary;
  final Color onSurface;
  final Color ink2;
  final Color ink3;
  final Color line;
  final Color line2;
  final Color primaryTint;
  final Color danger;
  final Color dangerBg;
  final Color bar;
  final Color bar2;
  final List<Color> chartSeries;
  final List<BoxShadow> shadowSm;
  final List<BoxShadow> shadowMd;

  static const light = AppPalette(
    primary: Color(0xFF0F766E),
    primaryVariant: Color(0xFF14B8A6),
    primaryInk: Color(0xFF0B5E57),
    accent: Color(0xFFF59E0B),
    accentInk: Color(0xFFB45309),
    accentBg: Color(0xFFFBEFCF),
    background: Color(0xFFFBF6EC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1ECDE),
    surfaceAlt2: Color(0xFFEEE7D7),
    onPrimary: Colors.white,
    onSurface: Color(0xFF23201A),
    ink2: Color(0xFF6B6455),
    // ink3: kagit zeminde >= 4.5:1 kontrast (WCAG AA); eskisi 9A917C (2.9:1).
    ink3: Color(0xFF736B5B),
    line: Color(0x1E786E50),
    line2: Color(0x33786E50),
    primaryTint: Color(0xFFE1F0EC),
    danger: Color(0xFFC2410C),
    dangerBg: Color(0xFFF8E0D2),
    bar: Color(0xFFC3E1DA),
    bar2: Color(0xFF8CC7BC),
    chartSeries: [
      Color(0xFF2A78D6), // mavi
      Color(0xFFEB6834), // turuncu
      Color(0xFF1BAF7A), // su yeşili
      Color(0xFFEDA100), // sarı
      Color(0xFFE87BA4), // pembe
      Color(0xFF008300), // yeşil
      Color(0xFF6250D6), // mor
      Color(0xFFE34948), // kırmızı
    ],
    shadowSm: [
      BoxShadow(color: Color(0x0D322A18), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F322A18), blurRadius: 22, offset: Offset(0, 8)),
    ],
    shadowMd: [
      BoxShadow(color: Color(0x12322A18), blurRadius: 14, offset: Offset(0, 6)),
      BoxShadow(
          color: Color(0x1F322A18), blurRadius: 50, offset: Offset(0, 22)),
    ],
  );

  static const dark = AppPalette(
    primary: Color(0xFF0B5E57),
    primaryVariant: Color(0xFF0F8C7F),
    primaryInk: Color(0xFF8AE9DB),
    accent: Color(0xFFD98A0A),
    accentInk: Color(0xFFFCD34D),
    accentBg: Color(0x29FBBF24),
    background: Color(0xFF171717),
    surface: Color(0xFF232323),
    surfaceAlt: Color(0xFF2B261C),
    surfaceAlt2: Color(0xFF332D22),
    onPrimary: Colors.white,
    onSurface: Color(0xFFF3EFE5),
    ink2: Color(0xFFBEB6A4),
    ink3: Color(0xFF8B8474),
    line: Color(0x17F0E6CD),
    line2: Color(0x29F0E6CD),
    primaryTint: Color(0x292DD4BF),
    danger: Color(0xFFF87171),
    dangerBg: Color(0x2CF87171),
    bar: Color(0xFF2C4B45),
    bar2: Color(0xFF3C6A62),
    chartSeries: [
      Color(0xFF3987E5),
      Color(0xFFD95926),
      Color(0xFF199E70),
      Color(0xFFC98500),
      Color(0xFFD55181),
      Color(0xFF008300),
      Color(0xFF9085E9),
      Color(0xFFE66767),
    ],
    shadowSm: [
      BoxShadow(color: Color(0x59000000), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x66000000), blurRadius: 22, offset: Offset(0, 8)),
    ],
    shadowMd: [
      BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6)),
      BoxShadow(
          color: Color(0x8C000000), blurRadius: 50, offset: Offset(0, 22)),
    ],
  );

  @override
  AppPalette copyWith({
    Color? primary,
    Color? primaryVariant,
    Color? primaryInk,
    Color? accent,
    Color? accentInk,
    Color? accentBg,
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceAlt2,
    Color? onPrimary,
    Color? onSurface,
    Color? ink2,
    Color? ink3,
    Color? line,
    Color? line2,
    Color? primaryTint,
    Color? danger,
    Color? dangerBg,
    Color? bar,
    Color? bar2,
    List<Color>? chartSeries,
    List<BoxShadow>? shadowSm,
    List<BoxShadow>? shadowMd,
  }) {
    return AppPalette(
      primary: primary ?? this.primary,
      primaryVariant: primaryVariant ?? this.primaryVariant,
      primaryInk: primaryInk ?? this.primaryInk,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      accentBg: accentBg ?? this.accentBg,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceAlt2: surfaceAlt2 ?? this.surfaceAlt2,
      onPrimary: onPrimary ?? this.onPrimary,
      onSurface: onSurface ?? this.onSurface,
      ink2: ink2 ?? this.ink2,
      ink3: ink3 ?? this.ink3,
      line: line ?? this.line,
      line2: line2 ?? this.line2,
      primaryTint: primaryTint ?? this.primaryTint,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      bar: bar ?? this.bar,
      bar2: bar2 ?? this.bar2,
      chartSeries: chartSeries ?? this.chartSeries,
      shadowSm: shadowSm ?? this.shadowSm,
      shadowMd: shadowMd ?? this.shadowMd,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryVariant: Color.lerp(primaryVariant, other.primaryVariant, t)!,
      primaryInk: Color.lerp(primaryInk, other.primaryInk, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentInk: Color.lerp(accentInk, other.accentInk, t)!,
      accentBg: Color.lerp(accentBg, other.accentBg, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      surfaceAlt2: Color.lerp(surfaceAlt2, other.surfaceAlt2, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      ink2: Color.lerp(ink2, other.ink2, t)!,
      ink3: Color.lerp(ink3, other.ink3, t)!,
      line: Color.lerp(line, other.line, t)!,
      line2: Color.lerp(line2, other.line2, t)!,
      primaryTint: Color.lerp(primaryTint, other.primaryTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      bar: Color.lerp(bar, other.bar, t)!,
      bar2: Color.lerp(bar2, other.bar2, t)!,
      chartSeries: [
        for (var i = 0; i < chartSeries.length; i++)
          Color.lerp(
              chartSeries[i],
              i < other.chartSeries.length
                  ? other.chartSeries[i]
                  : chartSeries[i],
              t)!,
      ],
      shadowSm: t < .5 ? shadowSm : other.shadowSm,
      shadowMd: t < .5 ? shadowMd : other.shadowMd,
    );
  }
}

/// Kısayol: `context.palette` ile palete eriş.
extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF0F766E),
      onPrimary: Colors.white,
      secondary: Color(0xFFF59E0B),
      onSecondary: Color(0xFF3A2A05),
      error: Color(0xFFC2410C),
      onError: Colors.white,
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF23201A),
      onSurfaceVariant: Color(0xFF6B6455),
      outline: Color(0xFF736B5B), // palette.ink3 ile ayni (AA kontrast)
      outlineVariant: Color(0x1F786E50),
      surfaceContainerHighest: Color(0xFFF1ECDE),
    );
    return _build(scheme,
        background: const Color(0xFFFBF6EC), palette: AppPalette.light);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF2DD4BF),
      onPrimary: Color(0xFF07322D),
      secondary: Color(0xFFD98A0A),
      onSecondary: Color(0xFF2A1D02),
      error: Color(0xFFF87171),
      onError: Color(0xFF3A0D0D),
      surface: Color(0xFF232323),
      onSurface: Color(0xFFF3EFE5),
      onSurfaceVariant: Color(0xFFBEB6A4),
      outline: Color(0xFF8B8474),
      outlineVariant: Color(0x17F0E6CD),
      surfaceContainerHighest: Color(0xFF2B261C),
    );
    return _build(scheme,
        background: const Color(0xFF171717), palette: AppPalette.dark);
  }

  static ThemeData _build(ColorScheme scheme,
      {required Color background, required AppPalette palette}) {
    final base = ThemeData(
        useMaterial3: true, colorScheme: scheme, brightness: scheme.brightness);
    final text = GoogleFonts.figtreeTextTheme(base.textTheme).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    // Cip metni: Figtree (textTheme'den), kalin.
    final chipText = (text.labelLarge ?? const TextStyle())
        .copyWith(fontSize: 13, fontWeight: FontWeight.w700);
    return base.copyWith(
      // Zemin rengi + saman kağıdı dokusu MaterialApp.builder'da veriliyor;
      // bu yüzden scaffold'lar saydam (doku tüm ekranlarda görünür).
      scaffoldBackgroundColor: Colors.transparent,
      extensions: [palette],
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium
            ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        titleLarge: text.titleLarge
            ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.figtree(
            color: scheme.onSurface,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3),
      ),
      dividerTheme:
          DividerThemeData(color: scheme.outlineVariant, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        hintStyle: TextStyle(color: scheme.outline),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: scheme.primary, width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      // Secili cip: zemin palette.primary, ikon (onay isareti) VE metin ayni
      // on-renk (onPrimary); secili olmayan: yuzey + ink2. Metin rengi durumdan
      // cozulur (WidgetStateColor), boylece ekranlar labelStyle vermeden
      // okunur kalir (eskiden ikon beyaza donup metin gri kaliyordu). Kontrast:
      // onPrimary/primary ve ink2/surfaceContainerHighest acik ve koyuda AA.
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: palette.primary,
        secondarySelectedColor: palette.primary,
        checkmarkColor: palette.onPrimary,
        side: WidgetStateBorderSide.resolveWith((s) => BorderSide(
            color: s.contains(WidgetState.selected) &&
                    !s.contains(WidgetState.disabled)
                ? palette.primary
                : scheme.outlineVariant)),
        // Cip yalniz metin RENGINI durumdan cozer (WidgetStateColor); stilin
        // geri kalani sabit olmali (WidgetStateTextStyle yazi tipini kaybeder).
        labelStyle: chipText.copyWith(
            // Secili ama pasif cip (or. adayin mevcut asamasi) de okunur kalir.
            color: WidgetStateColor.resolveWith((s) =>
                s.contains(WidgetState.selected)
                    ? palette.onPrimary
                    : (s.contains(WidgetState.disabled)
                        ? palette.ink3
                        : palette.ink2))),
        secondaryLabelStyle: chipText.copyWith(color: palette.onPrimary),
        iconTheme: IconThemeData(size: 16, color: palette.ink2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle:
              GoogleFonts.figtree(fontSize: 15, fontWeight: FontWeight.w800),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
          minimumSize: const Size(0, 46),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle:
              GoogleFonts.figtree(fontSize: 14, fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle:
              GoogleFonts.figtree(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// TEK yazi olcegi. Ekranlarda `fontSize:` gommek yerine bunu kullan:
/// `Text('x', style: context.type.caption)`; renk gerekiyorsa
/// `context.type.caption.copyWith(color: p.danger)`.
///
/// Olcek (pt): micro 11 · caption 12 · label 12.5 (kalin) · bodySm 13 ·
/// body 14 · button 14.5 · title 15.5 · subtitle 17 · headline 19 · kpi 20 ·
/// display 24. 11'in altina inilmez; ekranlarda `fontSize:` yazilmaz
/// (`ux_rules_test`). Yazi buyutme (textScaler) her token'a uygulanir.
/// Context olmayan yerde (CustomPainter) `HanioType(palette)`.
class HanioType {
  const HanioType(this._p);
  final AppPalette _p;

  /// Rozet, grafik etiketi, sayfalayici gibi en kucuk metin (ikincil renk).
  TextStyle get micro =>
      TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _p.ink3);

  /// Aciklama / alt satir (ikincil renk).
  TextStyle get caption => TextStyle(fontSize: 12, color: _p.ink3);

  /// Bolum etiketi, cip metni.
  TextStyle get label =>
      TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _p.ink2);

  /// Kart icindeki ikincil govde metni.
  TextStyle get bodySm => TextStyle(fontSize: 13, color: _p.ink2);

  /// Varsayilan govde metni.
  TextStyle get body => TextStyle(fontSize: 14, color: _p.onSurface);

  /// Dugme ve vurgulu satir basligi.
  TextStyle get button => TextStyle(
      fontSize: 14.5, fontWeight: FontWeight.w800, color: _p.onSurface);

  /// Kart / satir basligi.
  TextStyle get title => TextStyle(
      fontSize: 15.5, fontWeight: FontWeight.w800, color: _p.onSurface);

  /// Bolum / diyalog basligi.
  TextStyle get subtitle => TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.2,
      color: _p.onSurface);

  /// Sayfa ici buyuk baslik.
  TextStyle get headline => TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: _p.onSurface);

  /// KPI rakami.
  TextStyle get kpi => TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: _p.onSurface);

  /// Karsilama / pazarlama basligi (onboarding, giris paneli, buyuk tutar).
  TextStyle get display => TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
      color: _p.onSurface);
}

/// Kisayol: `context.type.caption`.
extension HanioTypeX on BuildContext {
  HanioType get type => HanioType(palette);
}
