import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/partner_repository.dart';
import '../logic/partner_detail_cubit.dart';
import '../partners_module.dart';

class PartnerDetailPage extends StatelessWidget {
  const PartnerDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PartnerDetailCubit(PartnerRepository(), id),
      child: _View(id: id),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.id});
  final String id;

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu partner ve ilişkili kayıtlar silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.palette.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<PartnerDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.goPartners();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _openContact(BuildContext context, {Map<String, dynamic>? contact}) async {
    final repo = PartnerRepository();
    await openCrudForm(
      context,
      config: contactFormConfig,
      initial: contact,
      onSave: (b) async {
        try {
          if (contact == null) {
            b['customer_id'] = id;
            await repo.createContact(b);
          } else {
            await repo.updateContact(contact['id'].toString(), b);
          }
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
      onDelete: contact == null
          ? null
          : () async {
              try {
                await repo.deleteContact(contact['id'].toString());
                return null;
              } catch (e) {
                return apiErrorMessage(e);
              }
            },
    );
    if (context.mounted) context.read<PartnerDetailCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartnerDetailCubit, PartnerDetailState>(
      builder: (context, state) {
        final body = switch (state.status) {
          PartnerDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          PartnerDetailStatus.error => HanioError(message: state.error, onRetry: () => context.read<PartnerDetailCubit>().load()),
          PartnerDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final p = context.palette;
          final loaded = state.status == PartnerDetailStatus.loaded;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.goPartners()),
                const SizedBox(width: 6),
                Text('Partner', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                if (loaded) ...[
                  IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => context.goEditPartner(id)),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
                ],
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(body: body);
      },
    );
  }

  Widget _content(BuildContext context, PartnerDetailState state) {
    final wide = isWide(context);
    final p = state.partner;

    final contactRows = <(IconData, String, String)>[
      (Icons.phone_outlined, 'Telefon', (p['phone'] ?? '').toString()),
      (Icons.chat_bubble_outline, 'WhatsApp', (p['whatsapp'] ?? '').toString()),
      (Icons.mail_outline, 'E-posta', (p['email'] ?? '').toString()),
      (Icons.language, 'Web', (p['website'] ?? '').toString()),
      (Icons.location_on_outlined, 'Şehir / İlçe',
          [p['city'], p['district']].where((e) => (e ?? '').toString().isNotEmpty).join(' / ')),
    ].where((r) => r.$3.isNotEmpty).toList();

    final officialRows = <(IconData, String, String)>[
      (Icons.receipt_long_outlined, 'Vergi No', (p['tax_number'] ?? '').toString()),
      (Icons.business_outlined, 'Vergi Dairesi', (p['tax_office'] ?? '').toString()),
      (Icons.schedule, 'Vade', p['payment_term_days'] == null ? '' : '${p['payment_term_days']} gün'),
      (Icons.route_outlined, 'Kaynak', (p['source'] ?? '').toString()),
    ].where((r) => r.$3.isNotEmpty).toList();

    final cards = <Widget>[
      _profileCard(context, p),
      _kpiGrid(context, p),
      if (contactRows.isNotEmpty) _infoCard(context, 'İletişim & Bilgiler', contactRows),
      _contactsCard(context, state.contacts),
      _ledgerCard(context, state.ledger),
      if (officialRows.isNotEmpty) _infoCard(context, 'Resmi Bilgiler', officialRows),
      _deleteButton(context),
    ];

    if (wide) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                children: [
                  for (var i = 0; i < cards.length; i++) ...[cards[i], if (i != cards.length - 1) const SizedBox(height: 12)],
                ],
              ),
            ),
          ),
        ],
      );
    }
    return HanioBody(children: cards);
  }

  Widget _profileCard(BuildContext context, Map<String, dynamic> p) {
    final pal = context.palette;
    final name = (p['name'] ?? '').toString();
    final sub = (p['type'] ?? '').toString();
    return HanioCard(
      child: Column(children: [
        HanioAvatar(name, size: 64),
        const SizedBox(height: 10),
        Text(name, textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: pal.onSurface)),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 13, color: pal.ink3)),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 7, alignment: WrapAlignment.center, children: [
          if (p['is_customer'] == true) const HanioChip('Müşteri', tone: HanioTone.teal),
          if (p['is_supplier'] == true) const HanioChip('Tedarikçi', tone: HanioTone.amber),
        ]),
        const SizedBox(height: 14),
        HanioButton('Düzenle', icon: Icons.edit_outlined, expand: true, onPressed: () => context.goEditPartner(id)),
      ]),
    );
  }

  Widget _kpiGrid(BuildContext context, Map<String, dynamic> p) {
    final pal = context.palette;
    final bal = (p['current_balance'] is num) ? (p['current_balance'] as num).toDouble() : 0.0;
    final credit = (p['credit_limit'] is num) ? (p['credit_limit'] as num).toDouble() : 0.0;
    return HanioKpiGrid(tiles: [
      HanioKpiTile(label: 'Net Bakiye', value: money(bal), valueColor: bal != 0 ? pal.danger : pal.onSurface),
      HanioKpiTile(label: 'Kredi Limiti', value: money(credit)),
      HanioKpiTile(label: 'Kullanılabilir', value: money(credit - bal)),
      HanioKpiTile(label: 'Vade', value: p['payment_term_days'] == null ? '—' : '${p['payment_term_days']} gün'),
    ]);
  }

  Widget _infoCard(BuildContext context, String title, List<(IconData, String, String)> rows) {
    return HanioSectionCard(
      label: title,
      child: Column(children: [
        for (var i = 0; i < rows.length; i++)
          HanioInfoRow(icon: rows[i].$1, label: rows[i].$2, value: rows[i].$3, divider: i != rows.length - 1),
      ]),
    );
  }

  Widget _contactsCard(BuildContext context, List<Map<String, dynamic>> contacts) {
    final pal = context.palette;
    return HanioSectionCard(
      label: 'Bağlantılar (${contacts.length})',
      action: HanioButton('Ekle', icon: Icons.person_add_alt_outlined, onPressed: () => _openContact(context)),
      child: contacts.isEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Kayıtlı kişi yok.', style: TextStyle(color: pal.ink3, fontSize: 13)),
            )
          : Column(children: [
              for (var i = 0; i < contacts.length; i++) _contactRow(context, contacts[i], i != contacts.length - 1),
            ]),
    );
  }

  Widget _contactRow(BuildContext context, Map<String, dynamic> ct, bool divider) {
    final pal = context.palette;
    final primary = ct['is_primary'] == true;
    final sub = [
      if ((ct['title'] ?? '').toString().isNotEmpty) ct['title'],
      if ((ct['phone'] ?? '').toString().isNotEmpty) ct['phone'],
    ].join('  ·  ');
    return InkWell(
      onTap: () => _openContact(context, contact: ct),
      child: Container(
        decoration: divider ? BoxDecoration(border: Border(bottom: BorderSide(color: pal.line))) : null,
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          HanioAvatar((ct['name'] ?? '').toString(), size: 36, icon: primary ? Icons.star : Icons.phone_outlined),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((ct['name'] ?? '').toString(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: pal.onSurface)),
              if (sub.isNotEmpty)
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: pal.ink3)),
            ]),
          ),
          Icon(Icons.edit_outlined, size: 18, color: pal.ink3),
        ]),
      ),
    );
  }

  Widget _ledgerCard(BuildContext context, List<Map<String, dynamic>> ledger) {
    final pal = context.palette;
    return HanioSectionCard(
      label: 'Cari Ekstre',
      child: ledger.isEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Hareket yok.', style: TextStyle(color: pal.ink3, fontSize: 13)),
            )
          : Column(children: [
              for (var i = 0; i < ledger.length; i++) _ledgerRow(context, ledger[i], i != ledger.length - 1),
            ]),
    );
  }

  Widget _ledgerRow(BuildContext context, Map<String, dynamic> e, bool divider) {
    final pal = context.palette;
    final debit = e['direction'] == 'debit';
    final color = debit ? pal.danger : pal.primaryInk;
    final bg = debit ? pal.dangerBg : pal.primaryTint;
    final date = (e['entry_date'] ?? '').toString().split('T').first;
    return Container(
      decoration: divider ? BoxDecoration(border: Border(bottom: BorderSide(color: pal.line))) : null,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Icon(debit ? Icons.arrow_outward : Icons.arrow_downward, size: 16, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${e['ref_type'] ?? 'Hareket'}${debit ? ' (Borç)' : ' (Alacak)'}',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: pal.onSurface)),
            Text(date, style: TextStyle(fontSize: 11.5, color: pal.ink3)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${debit ? '+' : '−'}${money(e['amount'])}', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14)),
          Text('Bakiye: ${money(e['balance_after'])}', style: TextStyle(fontSize: 11, color: pal.ink3)),
        ]),
      ]),
    );
  }

  Widget _deleteButton(BuildContext context) {
    final pal = context.palette;
    return Center(
      child: TextButton.icon(
        onPressed: () => _delete(context),
        icon: Icon(Icons.delete_outline, size: 18, color: pal.danger),
        label: Text('Partneri sil', style: TextStyle(color: pal.danger, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
