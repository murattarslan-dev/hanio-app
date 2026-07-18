import 'package:flutter/material.dart';

/// Marka paleti (teal) — mio-marka-kimligi.md
class AppColors {
  AppColors._();

  // Teal
  static const teal900 = Color(0xFF04342C); // en koyu, splash zemini
  static const teal600 = Color(0xFF0F6E56); // ana marka, logo, birincil buton
  static const teal400 = Color(0xFF5DCAA5); // vurgu, koyu zeminde logo
  static const teal200 = Color(0xFF9FE1CB); // acik vurgu, badge
  static const teal50 = Color(0xFFE1F5EE); // en acik, sayfa zemini

  // Notr
  static const ink = Color(0xFF2C2C2A); // birincil metin
  static const divider = Color(0xFFD3D1C7); // ikincil metin/ayrac
  static const neutral50 = Color(0xFFF1EFE8); // notr acik zemin
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.teal600,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.teal600,
      onPrimary: Colors.white,
      secondary: AppColors.teal400,
      surface: Colors.white,
      onSurface: AppColors.ink,
    );
    return _build(scheme, scaffold: AppColors.neutral50);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.teal600,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.teal400,
      onPrimary: AppColors.teal900,
      secondary: AppColors.teal200,
      surface: const Color(0xFF063A30),
    );
    return _build(scheme, scaffold: AppColors.teal900);
  }

  static ThemeData _build(ColorScheme scheme, {required Color scaffold}) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w500, // baslik: medium
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w500),
        titleLarge: TextStyle(fontWeight: FontWeight.w500),
        titleMedium: TextStyle(fontWeight: FontWeight.w500),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Not: Size.fromHeight genisligi sonsuz yapar ve Row icindeki butonlari
          // bozar. Sadece min yukseklik veriyoruz; tam-genislik butonlar zaten
          // stretch kolonlarda oldugu icin genis kalir.
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
