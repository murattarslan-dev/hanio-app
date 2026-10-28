import 'package:flutter/material.dart';

import '../../../../core/widgets/hanio_logo.dart';

/// Web'de (geniş ekran) auth ekranlarında sol marka paneli — teal band.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final band = Theme.of(context).colorScheme.primary;
    return Container(
      color: band,
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: const Color(0xFF0C3A30),
                  borderRadius: BorderRadius.circular(14)),
              alignment: Alignment.center,
              child: const HanioLogo(size: 28, color: Color(0xFF57C79A)),
            ),
            const SizedBox(width: 12),
            const Text('Hanio',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5)),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Sahanın nabzı,\ntek ekranda.',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    letterSpacing: -1)),
            const SizedBox(height: 18),
            Text(
              'Partner, ürün, sipariş ve tahsilatı; saha ekiplerin için sıcak ve sade bir CRM-ERP deneyiminde topladık.',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 16,
                  height: 1.6),
            ),
          ]),
          Row(children: [
            _stat('%86', 'Tahsilat oranı'),
            const SizedBox(width: 30),
            _stat('6 modül', 'Tek panelde'),
          ]),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800)),
        Text(label,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72), fontSize: 13)),
      ]);
}
