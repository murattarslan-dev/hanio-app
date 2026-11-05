import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Terim aciklamasi (i): dokununca / uzerine gelince kisa aciklama gosterir.
/// Dokunma hedefi 44 dp. Uzun paragraflar yerine tek satir + bu ikon.
class InfoTip extends StatelessWidget {
  const InfoTip(this.message, {super.key, this.size = 16, this.color});

  final String message;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: message,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 8),
      preferBelow: true,
      child: Semantics(
        button: true,
        label: 'Açıklama',
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Icon(Icons.info_outline, size: size, color: color ?? p.ink3),
          ),
        ),
      ),
    );
  }
}

/// Kisa terim aciklamalari (form, liste, detay ve KPI ekranlarinda ayni metin).
abstract final class PaymentTerms {
  static const unallocated =
      'Açıkta kalan (avans): henüz bir taksite bağlanmamış tutar. '
      '"Taksitlere bağla" ile sonradan siparişin taksitlerine mahsup edilir.';
  static const withholding =
      'Stopaj: ödemeden kesilip sizin adınıza vergi dairesine yatırılan gelir '
      'vergisi (ör. şahıstan kira). Tutardan düşülür, muhtasar beyanla ödenir.';
  static const accrual =
      'Tahakkuk: oluşan ama henüz ödenmemiş vergi / SGK borcu. '
      '"Vergi / SGK" ödemesi girilince kapanır.';
  static const carry =
      'Devreden KDV: indirilecek KDV hesaplanandan fazlaysa aradaki fark '
      'sonraki aya aktarılır ve o ayın ödenecek KDV\'sinden düşülür.';
  static const blocked =
      'Bloke: kart tahsilatının bankada bekletildiği gün sayısı. '
      'Tutar bu süre sonunda hesaba geçer.';
  static const unlink =
      'Bağlantıyı kaldır: tutarın bu taksitle eşleşmesini siler; tutar '
      'yeniden açıkta (avans) kalır, kayıt silinmez.';
}
