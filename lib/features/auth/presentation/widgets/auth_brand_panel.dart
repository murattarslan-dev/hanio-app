import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/brand_mark.dart';
import '../../../../l10n/l10n.dart';

/// Web'de (geniş ekran) auth ekranlarında sol marka paneli — teal band.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      color: p.primary,
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const BrandMarkRow(),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.authBrandHeadline,
                style: context.type.display.copyWith(
                    color: p.onPrimary, height: 1.1, letterSpacing: -1)),
            const SizedBox(height: 18),
            Text(
              context.l10n.authBrandBody,
              style: context.type.title.copyWith(
                  fontWeight: FontWeight.w400,
                  color: p.onPrimary.withValues(alpha: 0.85),
                  height: 1.6),
            ),
          ]),
          Row(children: [
            BrandStat('%86', context.l10n.authBrandStatCollection),
            const SizedBox(width: 30),
            BrandStat(context.l10n.authBrandStatModules,
                context.l10n.authBrandStatPanel),
          ]),
        ],
      ),
    );
  }
}
