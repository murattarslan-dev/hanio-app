import 'package:material_ui/material_ui.dart';

import '../../../../core/responsive/responsive_layout.dart';
import 'home_page_mobile.dart';
import 'home_page_web.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ResponsiveLayout(
      mobile: HomeMobilePage(),
      web: HomeWebPage(),
    );
  }
}
