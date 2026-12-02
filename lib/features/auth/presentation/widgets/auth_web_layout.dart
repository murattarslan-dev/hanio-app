import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/hanio_logo.dart';
import 'auth_brand_panel.dart';

/// Web auth ekranlari icin ortak duzen: genis ekranda sol marka paneli + sag kart,
/// dar ekranda tek sutun kart (ustte logo). `child` = sag taraftaki form icerigi.
class AuthWebLayout extends StatelessWidget {
  const AuthWebLayout({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;

        final card = Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: wide
                  ? child
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: HanioLogo(size: 64)),
                        const SizedBox(height: 24),
                        child,
                      ],
                    ),
            ),
          ),
        );

        if (!wide) return Scaffold(body: SafeArea(child: card));

        return Scaffold(
          body: Row(
            children: [
              const Expanded(flex: 5, child: AuthBrandPanel()),
              Expanded(flex: 4, child: card),
            ],
          ),
        );
      },
    );
  }
}
