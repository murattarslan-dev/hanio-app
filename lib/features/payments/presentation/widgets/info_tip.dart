import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';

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
        label: context.l10n.paymentsInfoTipSemantics,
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
  static String unallocated(BuildContext c) => c.l10n.paymentsTermUnallocated;
  static String withholding(BuildContext c) => c.l10n.paymentsTermWithholding;
  static String accrual(BuildContext c) => c.l10n.paymentsTermAccrual;
  static String carry(BuildContext c) => c.l10n.paymentsTermCarry;
  static String blocked(BuildContext c) => c.l10n.paymentsTermBlocked;
  static String unlink(BuildContext c) => c.l10n.paymentsTermUnlink;
}
