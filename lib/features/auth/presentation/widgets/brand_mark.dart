import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_logo.dart';

/// Teal marka zemini uzerindeki logo kutusu + "Hanio" yazisi. Giris ekraninin
/// marka paneli ve onboarding marka slayti ayni parcayi kullanir; renkler
/// paletten turetilir (koyu kutu = ana rengin koyulastirilmisi).
class BrandMarkRow extends StatelessWidget {
  const BrandMarkRow({super.key, this.box = 44, this.fontSize = 24});

  final double box;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: box,
        height: box,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: Color.alphaBlend(
                Colors.black.withValues(alpha: .45), p.primary),
            borderRadius: BorderRadius.circular(14)),
        child: HanioLogo(size: box * .63, color: p.primaryVariant),
      ),
      const SizedBox(width: 12),
      Text('Hanio',
          style: TextStyle(
              color: p.onPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -.5)),
    ]);
  }
}

/// Marka panelindeki istatistik (deger + etiket), teal zemin uzerinde.
class BrandStat extends StatelessWidget {
  const BrandStat(this.value, this.label, {super.key});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: TextStyle(
                  color: p.onPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          Text(label,
              style: TextStyle(
                  color: p.onPrimary.withValues(alpha: .78), fontSize: 13)),
        ]);
  }
}
