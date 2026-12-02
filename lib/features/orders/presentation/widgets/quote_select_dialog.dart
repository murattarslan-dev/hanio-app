import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../l10n/l10n.dart';

/// Teklif temizligi icin secimli onay: sonucu anlatan metin + teklif listesi
/// (hepsi secili baslar). Onaylanirsa secilen id'ler, vazgecilirse null doner.
/// Toplu iptal ("Diger acik teklifleri iptal et") ve iptal edilenleri silme
/// ayni pencereyi kullanir; ikisi de geri donussuz oldugu icin tehlike renginde.
Future<List<String>?> showQuoteSelectDialog(
  BuildContext context, {
  required String title,
  required String intro,
  required String confirmLabel,
  required List<Map<String, dynamic>> quotes,
}) async {
  final selected = {for (final q in quotes) '${q['id']}'};
  final ok = await confirmAction(
    context,
    title: title,
    confirmLabel: confirmLabel,
    content: SizedBox(
      width: 420,
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(intro,
                style: ctx.type.bodySm
                    .copyWith(color: ctx.palette.ink2, height: 1.4)),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final q in quotes)
                    QuoteSelectTile(
                      quote: q,
                      selected: selected.contains('${q['id']}'),
                      onChanged: (v) => setState(() => v
                          ? selected.add('${q['id']}')
                          : selected.remove('${q['id']}')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (!ok) return null;
  // Sira listedeki gibi kalsin (API hata mesajinda ilk sorunlu teklifi yazar).
  return [
    for (final q in quotes)
      if (selected.contains('${q['id']}')) '${q['id']}'
  ];
}

/// Secim satiri: kod, tarih ve tutar.
class QuoteSelectTile extends StatelessWidget {
  const QuoteSelectTile({
    super.key,
    required this.quote,
    required this.selected,
    required this.onChanged,
  });

  final Map<String, dynamic> quote;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final code = (quote['code'] ?? '').toString();
    final cur = (quote['currency'] ?? '').toString();
    final customer = (quote['customer_name'] ?? '').toString();
    return CheckboxListTile(
      value: selected,
      onChanged: (v) => onChanged(v ?? false),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(code.isEmpty ? context.l10n.ordersFallbackTitle : code,
          style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
      subtitle: Text(
        [
          if (customer.isNotEmpty) customer,
          dayText(quote['order_date']),
          money(quote['grand_total'], currency: cur),
        ].join(' · '),
        style: context.type.caption,
      ),
    );
  }
}
