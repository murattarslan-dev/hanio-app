import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/contact_links.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../logic/collection_rules.dart';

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
            Text(label, style: TextStyle(fontSize: 11.5, color: p.ink3)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(v, currency: 'TRY'),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: color ?? p.onSurface)),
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
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: p.onSurface)),
              const SizedBox(height: 2),
              Text(
                  [
                    overdueText(days),
                    if (rep.isNotEmpty) rep,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: days > 0 ? p.danger : p.ink3,
                      fontWeight: days > 0 ? FontWeight.w700 : null)),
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
          amount('Vadesi geçen', overdue,
              color: overdue > 0.005 ? p.danger : null),
          amount('7 gün içinde', item['due_week_amount']),
          amount('Açık alacak', item['open_amount']),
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
                  style: TextStyle(fontSize: 12.5, color: p.ink2)),
            ),
          ]),
        ],
        if (last != null && (last['note'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '“${last['note']}”${(last['user_name'] ?? '').toString().isEmpty ? '' : ' — ${last['user_name']}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 12.5, color: p.ink3, fontStyle: FontStyle.italic),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.icon(
            onPressed: onCollect,
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: const Text('Tahsilat al'),
          ),
          OutlinedButton.icon(
            onPressed: onNote,
            icon: const Icon(Icons.edit_note, size: 18),
            label: const Text('Not / söz'),
          ),
          if (phone.isNotEmpty) ...[
            IconButton(
              tooltip: 'Ara',
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
              icon: Icon(Icons.call_outlined, color: p.primary),
            ),
            IconButton(
              tooltip: 'WhatsApp',
              onPressed: () => openWhatsAppChat(phone, ''),
              icon: Icon(Icons.chat_outlined, color: p.primary),
            ),
          ],
          IconButton(
            tooltip: 'Partner detayı',
            onPressed: onPartner,
            icon: Icon(Icons.person_outline, color: p.ink3),
          ),
        ]),
      ]),
    );
  }
}
