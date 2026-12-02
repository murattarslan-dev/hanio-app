import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../orders/orders_module.dart';
import '../../data/partner_overdue.dart';
import '../../logic/payment_reminder.dart';
import 'partner_visuals.dart';
import '../../../../l10n/l10n.dart';

/// "Vadesi Geçen Ödemeler" karti — GET /customers/:id/overdue.
/// Her satir bir gecikmis taksit: siparis kodu (dokununca siparis detayi),
/// vade + gecikme, kalan tutar ve "Ödeme iste" (hatirlatma sheet'i).
/// Gecikme yoksa kart cizilmez.
class PartnerOverdueCard extends StatelessWidget {
  const PartnerOverdueCard(
      {super.key, required this.overdue, required this.onRequest});

  final PartnerOverdue overdue;

  /// "Ödeme iste": satirin siparisine ait tum gecikmis taksitlerle acilir.
  final ValueChanged<PartnerOverdueInstallment> onRequest;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (overdue.isEmpty) return const SizedBox.shrink();
    final items = overdue.items;
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PartnerSectionHeader(
          label: context.l10n.partnersOverdueTitle,
          count: items.length,
          trailing: Text(tl(overdue.totalTry),
              style: context.type.title.copyWith(color: p.danger)),
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < items.length; i++)
          _row(context, items[i], i != items.length - 1),
      ]),
    );
  }

  Widget _row(BuildContext context, PartnerOverdueInstallment t, bool divider) {
    final p = context.palette;
    final due = t.dueDate == null
        ? ''
        : context.l10n.partnersOverdueDue(formatDay(t.dueDate!));
    final seq = context.l10n.partnersOverdueInstallment(t.seq);
    return Container(
      decoration: divider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Siparis kodu + tutar ust satirda; taksit/vade alt satirda (dar
        // ekranda tasmasin).
        Row(children: [
          Flexible(
            child: InkWell(
              onTap: t.orderId.isEmpty
                  ? null
                  : () => context.goOrderDetail(t.orderId),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                // dokunma hedefi >= 44 dp
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.receipt_long_outlined, size: 16, color: p.ink2),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.button.copyWith(color: p.primary)),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Spacer(),
          Text(money(t.remaining, currency: t.currency),
              style: context.type.button),
        ]),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 2),
          child: Text('$seq${due.isEmpty ? '' : ' · $due'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            HanioChip(overdueLabel(t.daysOverdue),
                tone: HanioTone.danger, icon: Icons.schedule),
            PartnerTintButton(
                label: context.l10n.partnersOverdueRequest,
                icon: Icons.notifications_active_outlined,
                onPressed: () => onRequest(t)),
          ],
        ),
      ]),
    );
  }
}
