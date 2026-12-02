import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Ekran goruntusunu tarayici penceresi gibi cerceveler (genis duzen).
class BrowserFrame extends StatelessWidget {
  const BrowserFrame({super.key, required this.image});

  final String image;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line2),
        boxShadow: p.shadowMd,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          height: 34,
          color: p.surfaceAlt,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            _dot(p.danger.withValues(alpha: .7)),
            const SizedBox(width: 6),
            _dot(p.accent.withValues(alpha: .8)),
            const SizedBox(width: 6),
            _dot(p.primaryVariant.withValues(alpha: .8)),
            const SizedBox(width: 14),
            Expanded(
              child: Container(
                height: 18,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                    color: p.surface, borderRadius: BorderRadius.circular(6)),
                child: Text('hanio.app',
                    style: TextStyle(
                        fontSize: 10.5,
                        color: p.ink3,
                        fontWeight: FontWeight.w600)),
              ),
            ),
          ]),
        ),
        AspectRatio(
          aspectRatio: 1280 / 800,
          child: Image.asset(image,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.medium),
        ),
      ]),
    );
  }

  Widget _dot(Color c) => Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle));
}

/// Ekran goruntusunu telefon govdesi gibi cerceveler (dar duzen).
/// Yukseklik disaridan sinirlanir; gorsel ustten hizalanip alti kirpilir.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.image});

  final String image;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AspectRatio(
      aspectRatio: 390 / 560,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        decoration: BoxDecoration(
          color: p.onSurface.withValues(alpha: .92),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: p.shadowMd,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Image.asset(image,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}
