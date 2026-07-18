import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'app_sidebar.dart';

/// Home + modul ekranlarini sarar. Web'de sol sidebar sabit kalir,
/// icerik (child) degisir. Mobilde child oldugu gibi doner.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;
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
