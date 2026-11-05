import 'package:flutter/material.dart';

import '../analytics/ux_metrics.dart';
import '../theme/app_theme.dart';

/// Tek onay diyalogu. Geri donussuz / yikici islemler (iptal, silme, cikis,
/// birlestirme) icin `destructive: true` (varsayilan) birincil dugmeyi tehlike
/// rengine boyar. [message] sonucu acikca anlatmali ("Bu islem geri alinamaz.").
///
/// Kullanim:
/// ```dart
/// if (!await confirmAction(context,
///     title: 'Sayım iptal edilsin mi?',
///     message: 'Girilen tüm sayımlar silinir. Bu işlem geri alınamaz.',
///     confirmLabel: 'Sayımı iptal et')) return;
/// ```
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  Widget? content,
  required String confirmLabel,
  String cancelLabel = 'Vazgeç',
  bool destructive = true,
}) async {
  final p = context.palette;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: content ??
          (message == null
              ? null
              : SingleChildScrollView(
                  child: Text(message,
                      style: TextStyle(color: p.ink2, height: 1.4)))),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancelLabel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: p.danger, foregroundColor: p.onPrimary)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  UxMetrics.confirm(destructive: destructive, confirmed: ok == true);
  return ok == true;
}

/// Kaydedilmemis degisiklikleri atma onayi (form "Vazgeç"/geri).
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final left = await confirmAction(
    context,
    title: 'Değişiklikler kaydedilmedi',
    message: 'Girdiğin bilgiler kaybolacak. Çıkmak istiyor musun?',
    confirmLabel: 'Çık',
    cancelLabel: 'Düzenlemeye dön',
  );
  UxMetrics.formDiscard(left: left);
  return left;
}
