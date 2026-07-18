import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Platforma gore sayfa secer: web ayri, mobil ayri tasarim.
/// Cubit / repository / widget'lar paylasilir; yalnizca bu katman ayrisir.
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({super.key, required this.mobile, required this.web});

  final Widget mobile;
  final Widget web;

  @override
  Widget build(BuildContext context) => kIsWeb ? web : mobile;
}
