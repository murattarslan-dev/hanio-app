import 'package:flutter/widgets.dart';

/// Sidebar'li (desktop) tasarima gecis esigi. Altinda mobil gorunum kullanilir.
const double kWideBreakpoint = 900;

/// Ekran genisligi esigin uzerindeyse "genis" (desktop) sayilir.
bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kWideBreakpoint;

/// Genislige gore sayfa secer: genis -> desktop tasarimi, dar -> mobil tasarim.
/// (Eskiden platforma gore ayiriyordu; artik pencere genisligine gore.)
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({super.key, required this.mobile, required this.web});

  final Widget mobile;
  final Widget web;

  @override
  Widget build(BuildContext context) => isWide(context) ? web : mobile;
}
