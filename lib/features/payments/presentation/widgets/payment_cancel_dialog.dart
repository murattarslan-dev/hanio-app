import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';

/// Iptal onayi: neden (opsiyonel) + ters kayit uyarisi. Onaylanirsa neden
/// metnini (bos olabilir), vazgecilirse null doner.
/// [note]: ek uyari (orn. tedarikciye bagli hesapta "Bagli ODM-0001 kaydi da iptal edilir").
Future<String?> showPaymentCancelDialog(BuildContext context,
    {required String title, String? note}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CancelDialog(title: title, note: note),
  );
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.title, this.note});
  final String title;
  final String? note;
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
      title: Text(context.l10n.paymentsCancelDialogTitle(widget.title)),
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
                      [
                        context.l10n.paymentsCancelDialogWarning,
                        if (widget.note != null) widget.note!,
                      ].join(' '),
                      style: context.type.label.copyWith(color: p.danger))),
            ]),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('cancel-reason'),
            controller: _c,
            maxLines: 2,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
                labelText: context.l10n.paymentsCancelReasonLabel,
                hintText: context.l10n.paymentsCancelReasonHint),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelForm)),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: p.danger, foregroundColor: p.onPrimary),
            onPressed: () => Navigator.of(context).pop(_c.text),
            child: Text(context.l10n.paymentsCancelConfirm)),
      ],
    );
  }
}
