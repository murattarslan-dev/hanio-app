import 'package:material_ui/material_ui.dart';

import '../widgets/dashboard_body.dart';

/// Ana ekran (mobil). Modul navigasyonu artik alttaki "hub" bottom sheet'inde;
/// eski redundant Drawer kaldirildi (tek nav merkezi).
class HomeMobilePage extends StatelessWidget {
  const HomeMobilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(child: DashboardBody(showMenu: false)),
    );
  }
}
