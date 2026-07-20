import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/mio_logo.dart';

/// Web'de (genis ekran) uc auth ekraninda da sabit duran sol marka paneli.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  static const _features = <_Feature>[
    _Feature(Icons.groups_outlined, 'Cari ve tedarikci takibi',
        'Musteri ve tedarikcilerini tek yerde yonet'),
    _Feature(Icons.account_balance_wallet_outlined, 'Anlik tahsilat ve bakiye',
        'Kasa, cek ve vadeli tahsilati canli gor'),
    _Feature(Icons.inventory_2_outlined, 'Stok ve siparis yonetimi',
        'Depodan araca stok, uctan uca siparis'),
    _Feature(Icons.location_on_outlined, 'Saha ziyaret ve rota',
        'Check-in/out, konum ve ziyaret notlari'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.teal900,
      padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MioLogo(size: 44, color: AppColors.teal400),
              const SizedBox(width: 12),
              Text('Hanio',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      )),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Sirket verinle konusan asistan',
              style: TextStyle(color: AppColors.teal200, fontSize: 15)),
          const SizedBox(height: 44),
          for (final f in _features) _FeatureRow(f),
        ],
      ),
    );
  }
}

class _Feature {
  const _Feature(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow(this.f);
  final _Feature f;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(f.icon, color: AppColors.teal200, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.title,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500)),
                const SizedBox(height: 3),
                Text(f.subtitle,
                    style: const TextStyle(color: AppColors.teal200, fontSize: 13, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
