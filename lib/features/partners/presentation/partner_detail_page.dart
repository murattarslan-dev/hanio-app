import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/partner_repository.dart';
import '../logic/partner_detail_cubit.dart';

const _brand = Color(0xFF0F6E56);
const _red = Color(0xFFDC2626);
const _green = Color(0xFF059669);
const _blue = Color(0xFF2563EB);
const _amber = Color(0xFFD97706);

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
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<PartnerDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.go('/m/customers');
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
      onDelete: contact == null ? null : () async {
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
        final loaded = state.status == PartnerDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => context.go('/m/customers/$id/edit')),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          PartnerDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          PartnerDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          PartnerDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/customers')),
                const SizedBox(width: 6),
                Text('Partner', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('Partner'),
            leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/customers')),
            actions: actions,
          ),
          body: body,
        );
      },
    );
  }

  Widget _content(BuildContext context, PartnerDetailState state) {
    final wide = isWide(context);
    final p = state.partner;
    final sections = <Widget>[
      _header(context, p),
      const SizedBox(height: 16),
      _kpis(context, p),
      const SizedBox(height: 16),
    ];
    final contactCard = _infoCard(context, 'İletişim', [
      ('Telefon', p['phone']), ('E-posta', p['email']), ('WhatsApp', p['whatsapp']),
      ('Web', p['website']), ('Şehir', [p['city'], p['district']].where((e) => (e ?? '').toString().isNotEmpty).join(' / ')),
    ]);
    final officialCard = _infoCard(context, 'Resmi bilgi', [
      ('Vergi No', p['tax_number']), ('Vergi Dairesi', p['tax_office']),
      ('Vade', p['payment_term_days'] == null ? '' : '${p['payment_term_days']} gün'), ('Kaynak', p['source']),
    ]);
    final contactsCard = _contactsCard(context, state.contacts);
    final ledgerCard = _ledgerCard(context, state.ledger);

    if (wide) {
      sections.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: [contactsCard, const SizedBox(height: 16), ledgerCard])),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: Column(children: [contactCard, const SizedBox(height: 16), officialCard])),
      ]));
    } else {
      sections.addAll([contactCard, const SizedBox(height: 16), contactsCard, const SizedBox(height: 16), ledgerCard, const SizedBox(height: 16), officialCard]);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: sections))),
      ],
    );
  }

  Widget _header(BuildContext context, Map<String, dynamic> p) {
    final name = (p['name'] ?? '').toString();
    final avatar = (p['avatar_url'] ?? '').toString();
    return Row(children: [
      Container(
        width: 56, height: 56, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: _brand, borderRadius: BorderRadius.circular(16)),
        child: avatar.isEmpty
            ? Center(child: Text(_initials(name), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 19)))
            : Image.network(avatar, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.business, color: Colors.white)),
      ),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          if (p['is_customer'] == true) _tag('Müşteri', _green),
          if (p['is_supplier'] == true) _tag('Tedarikçi', _blue),
          if ((p['type'] ?? '').toString().isNotEmpty) _tag(p['type'].toString(), const Color(0xFF6B7B75)),
        ]),
      ])),
    ]);
  }

  Widget _kpis(BuildContext context, Map<String, dynamic> p) {
    final bal = (p['current_balance'] is num) ? (p['current_balance'] as num).toDouble() : 0.0;
    final credit = (p['credit_limit'] is num) ? (p['credit_limit'] as num).toDouble() : 0.0;
    Widget k(String l, String v, Color c) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c, letterSpacing: -.4))),
            ]),
          ),
        );
    return Row(children: [
      k('Bakiye', money(bal), bal != 0 ? _red : Theme.of(context).colorScheme.onSurface),
      const SizedBox(width: 10),
      k('Kredi limiti', money(credit), Theme.of(context).colorScheme.onSurface),
      const SizedBox(width: 10),
      k('Kullanılabilir', money(credit - bal), Theme.of(context).colorScheme.onSurface),
    ]);
  }

  Widget _card(BuildContext context, {required String title, Widget? trailing, required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))), if (trailing != null) trailing]),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _infoCard(BuildContext context, String title, List<(String, dynamic)> rows) {
    final scheme = Theme.of(context).colorScheme;
    final visible = rows.where((r) => (r.$2 ?? '').toString().isNotEmpty).toList();
    return _card(context, title: title, child: Column(children: [
      for (final r in visible)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(child: Text(r.$1, style: TextStyle(color: scheme.outline, fontSize: 13))),
            Flexible(child: Text(r.$2.toString(), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
        ),
      if (visible.isEmpty) Text('—', style: TextStyle(color: scheme.outline)),
    ]));
  }

  Widget _contactsCard(BuildContext context, List<Map<String, dynamic>> contacts) {
    final scheme = Theme.of(context).colorScheme;
    return _card(context,
        title: 'Bağlantılar (${contacts.length})',
        trailing: TextButton.icon(onPressed: () => _openContact(context), icon: const Icon(Icons.person_add_alt_outlined, size: 18), label: const Text('Ekle')),
        child: contacts.isEmpty
            ? Text('Bağlantı yok', style: TextStyle(color: scheme.outline))
            : Column(children: [
                for (final ct in contacts)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: CircleAvatar(
                      backgroundColor: ct['is_primary'] == true ? const Color(0xFFFBF0E0) : scheme.surfaceContainerHighest,
                      child: Icon(ct['is_primary'] == true ? Icons.star : Icons.person_outline, color: ct['is_primary'] == true ? _amber : scheme.outline, size: 18),
                    ),
                    title: Text((ct['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      if ((ct['title'] ?? '').toString().isNotEmpty) ct['title'],
                      if ((ct['phone'] ?? '').toString().isNotEmpty) ct['phone'],
                      if ((ct['email'] ?? '').toString().isNotEmpty) ct['email'],
                    ].join('  ·  ')),
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: () => _openContact(context, contact: ct),
                  ),
              ]));
  }

  Widget _ledgerCard(BuildContext context, List<Map<String, dynamic>> ledger) {
    final scheme = Theme.of(context).colorScheme;
    return _card(context, title: 'Cari ekstre', child: ledger.isEmpty
        ? Text('Hareket yok', style: TextStyle(color: scheme.outline))
        : Column(children: [for (final e in ledger) _ledgerRow(context, e)]));
  }

  Widget _ledgerRow(BuildContext context, Map<String, dynamic> e) {
    final debit = e['direction'] == 'debit';
    final color = debit ? _red : _green;
    final date = (e['entry_date'] ?? '').toString().split('T').first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${e['ref_type'] ?? 'Hareket'}${debit ? ' (Borç)' : ' (Alacak)'}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          Text(date, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${debit ? '+' : '−'}${money(e['amount'])}', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          Text('Bakiye: ${money(e['balance_after'])}', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.outline)),
        ]),
      ]),
    );
  }

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      );

  String _initials(String name) {
    final t = name.trim();
    if (t.isEmpty) return '?';
    return t.split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
  }
}
