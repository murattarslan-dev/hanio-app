import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Iptal onayi: neden (opsiyonel) + ters kayit uyarisi. Onaylanirsa neden
/// metnini (bos olabilir), vazgecilirse null doner.
Future<String?> showPaymentCancelDialog(BuildContext context,
    {required String title}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CancelDialog(title: title),
  );
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.title});
  final String title;
  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text('${widget.title} iptal edilsin mi?'),
      // Kucuk ekranda / klavye acikken tasmasin.
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: p.dangerBg, borderRadius: BorderRadius.circular(10)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: p.danger),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(
                      'Kasa, cari ve taksit etkisi iptal tarihine ters kayıtla geri alınır. '
                      'Kayıt silinmez, "İptal edildi" olarak kalır. Bu işlem geri alınamaz.',
                      style: context.type.label.copyWith(color: p.danger))),
            ]),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('cancel-reason'),
            controller: _c,
            maxLines: 2,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
                labelText: 'Neden (isteğe bağlı)',
                hintText: 'Örn. yanlış tutar'),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Vazgeç')),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: p.danger, foregroundColor: p.onPrimary),
            onPressed: () => Navigator.of(context).pop(_c.text),
            child: const Text('İptal et')),
      ],
    );
  }
}
