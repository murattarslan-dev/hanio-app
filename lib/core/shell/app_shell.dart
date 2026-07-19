import 'package:flutter/material.dart';

import '../responsive/responsive_layout.dart';
import 'app_sidebar.dart';

/// Home + modul ekranlarini sarar. Genis (desktop) ekranda sol sidebar sabit
/// kalir, icerik (child) degisir. Dar ekranda (mobil/mobil-genislikte web)
/// child oldugu gibi doner ve kendi AppBar'ini kullanir.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isWide(context)) return child;
    return Scaffold(
      body: Row(
        children: [
          AppSidebar(location: location),
          Expanded(child: child),
        ],
      ),
    );
  }
}
