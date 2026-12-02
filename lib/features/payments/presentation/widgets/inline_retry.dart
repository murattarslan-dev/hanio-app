import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';

/// Kart/bolum ici kucuk hata satiri: "X yüklenemedi" + "Tekrar dene".
/// Yan veri (ozet, tahmin, oneriler) yuklenemezse bolum sessizce gizlenmez,
/// sayfanin geri kalani calismaya devam eder.
class InlineRetry extends StatelessWidget {
  const InlineRetry({
    super.key,
    required this.message,
    this.onRetry,
    this.busy = false,
    this.dense = false,
  });

  final String message;
  final VoidCallback? onRetry;

  /// Tekrar deneme suruyor (dugme kilitli).
  final bool busy;

  /// Form alani altinda ipucu gibi (cercevesiz, kucuk).
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = Row(children: [
      Icon(Icons.error_outline, size: dense ? 16 : 18, color: p.danger),
      const SizedBox(width: 8),
      Expanded(
        child: Text(message,
            style: (dense ? context.type.caption : context.type.bodySm)
                .copyWith(color: p.ink2)),
      ),
      if (onRetry != null)
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: busy ? null : onRetry,
          child: busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(context.l10n.commonRetry),
        ),
    ]);
    if (dense) return row;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
      ),
      child: row,
    );
  }
}
