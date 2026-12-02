import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// Marka logosu. Koyu zeminde teal400, acik zeminde teal600 ile boyanir
/// (tek path/tek renk — her zeminde silueti korur).
class HanioLogo extends StatelessWidget {
  const HanioLogo({super.key, this.size = 64, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = color ??
        (isDark ? context.palette.primaryVariant : context.palette.primary);
    return SvgPicture.asset(
      'assets/hanio_logo.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
}
