import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/brand_mark.dart';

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
            Text('Sahanın nabzı,\ntek ekranda.',
                style: TextStyle(
                    color: p.onPrimary,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    letterSpacing: -1)),
            const SizedBox(height: 18),
            Text(
              'Partner, ürün, sipariş ve tahsilatı; saha ekiplerin için sıcak ve sade bir CRM-ERP deneyiminde topladık.',
              style: TextStyle(
                  color: p.onPrimary.withValues(alpha: 0.85),
                  fontSize: 16,
                  height: 1.6),
            ),
          ]),
          const Row(children: [
            BrandStat('%86', 'Tahsilat oranı'),
            SizedBox(width: 30),
            BrandStat('6 modül', 'Tek panelde'),
          ]),
        ],
      ),
    );
  }
}
