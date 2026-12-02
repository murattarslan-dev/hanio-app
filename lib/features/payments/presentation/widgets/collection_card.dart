import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/contact_links.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../logic/collection_rules.dart';
import '../../../../l10n/l10n.dart';

double _n(dynamic v) => v is num ? v.toDouble() : (parseNum(v) ?? 0);

/// Tahsilat takibi listesinde tek cari karti.
class CollectionCard extends StatelessWidget {
  const CollectionCard({
    super.key,
    required this.item,
    required this.onOpen,
    required this.onCollect,
    required this.onNote,
    required this.onPartner,
  });

  final Map<String, dynamic> item;
  final VoidCallback onOpen;
  final VoidCallback onCollect;
  final VoidCallback onNote;
  final VoidCallback onPartner;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (item['name'] ?? '').toString();
    final rep = (item['assigned_user_name'] ?? '').toString();
    final phone = (item['phone'] ?? '').toString();
    final overdue = _n(item['overdue_amount']);
    final days = (item['days_overdue'] as num?)?.toInt() ?? 0;
    final bucket = (item['bucket'] ?? '').toString();
    final promise = item['promise'] is Map
        ? Map<String, dynamic>.from(item['promise'] as Map)
        : null;
    final last = item['last_note'] is Map
        ? Map<String, dynamic>.from(item['last_note'] as Map)
        : null;

    Widget amount(String label, dynamic v, {Color? color}) => Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.type.caption),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(v, currency: 'TRY'),
                  style: context.type.button
                      .copyWith(color: color ?? p.onSurface)),
            ),
          ]),
        );

    return HanioCard(
      onTap: onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.title),
              const SizedBox(height: 2),
              Text(
                  [
                    overdueText(days),
                    if (rep.isNotEmpty) rep,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.label.copyWith(
                    color: days > 0 ? p.danger : p.ink3,
                    fontWeight: days > 0 ? FontWeight.w700 : null,
                  )),
            ]),
          ),
          if (overdue > 0.005 && agingLabels[bucket] != null) ...[
            const SizedBox(width: 8),
            HanioChip(agingLabels[bucket]!,
                tone: bucket == '0_30' ? HanioTone.amber : HanioTone.danger),
          ],
        ]),
        const SizedBox(height: 12),
        Row(children: [
          amount(context.l10n.paymentsCollOverdue, overdue,
              color: overdue > 0.005 ? p.danger : null),
          amount(context.l10n.paymentsCollDueWeek, item['due_week_amount']),
          amount(context.l10n.paymentsCollOpen, item['open_amount']),
        ]),
        if (promise != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            HanioChip(
              promiseStateLabels[promise['state']] ?? '',
              icon: Icons.handshake_outlined,
              tone: switch (promise['state']) {
                'late' => HanioTone.danger,
                'due_today' => HanioTone.amber,
                _ => HanioTone.teal,
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(promiseText(promise),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.label),
            ),
          ]),
        ],
        if (last != null && (last['note'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '“${last['note']}”${(last['user_name'] ?? '').toString().isEmpty ? '' : ' — ${last['user_name']}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.label.copyWith(
              color: p.ink3,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.icon(
            onPressed: onCollect,
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: Text(context.l10n.paymentsCollectAction),
          ),
          OutlinedButton.icon(
            onPressed: onNote,
            icon: const Icon(Icons.edit_note, size: 18),
            label: Text(context.l10n.paymentsCollNoteAction),
          ),
          if (phone.isNotEmpty) ...[
            IconButton(
              tooltip: context.l10n.paymentsCallTooltip,
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
              icon: Icon(Icons.call_outlined, color: p.primary),
            ),
            IconButton(
              tooltip: context.l10n.paymentsWhatsAppTooltip,
              onPressed: () => openWhatsAppChat(phone, ''),
              icon: Icon(Icons.chat_outlined, color: p.primary),
            ),
          ],
          IconButton(
            tooltip: context.l10n.paymentsPartnerDetailTooltip,
            onPressed: onPartner,
            icon: Icon(Icons.person_outline, color: p.ink3),
          ),
        ]),
      ]),
    );
  }
}
