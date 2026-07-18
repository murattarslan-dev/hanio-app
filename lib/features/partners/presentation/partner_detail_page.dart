import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/partner_repository.dart';
import '../logic/partner_detail_cubit.dart';

class PartnerDetailPage extends StatelessWidget {
  const PartnerDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PartnerDetailCubit(PartnerRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  Future<void> _edit(BuildContext context, Map<String, dynamic> partner) async {
    final cfg = moduleByKey('customers')!;
    final repo = PartnerRepository();
    await openCrudForm(
      context,
      config: cfg,
      initial: partner,
      onSave: (b) async {
        try {
          await repo.update(id, b);
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
    );
    if (context.mounted) context.read<PartnerDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu partner ve iliskili kayitlar silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
        final loaded = state.status == PartnerDetailStatus.loaded;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Partner'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/customers')),
            actions: loaded
                ? [
                    IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, state.partner)),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
                  ]
                : null,
          ),
          body: switch (state.status) {
            PartnerDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            PartnerDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            PartnerDetailStatus.loaded => _body(context, state),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, PartnerDetailState state) {
    final p = state.partner;
    final scheme = Theme.of(context).colorScheme;

    Widget infoRow(String label, dynamic value) {
      if ((value ?? '').toString().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: scheme.outline))),
          Expanded(child: Text(value.toString())),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text((p['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          if (p['is_customer'] == true) const Chip(label: Text('Musteri')),
          if (p['is_supplier'] == true) const Chip(label: Text('Tedarikci')),
          if ((p['type'] ?? '').toString().isNotEmpty) Chip(label: Text(p['type'].toString())),
        ]),
        const SizedBox(height: 16),
        infoRow('Telefon', p['phone']),
        infoRow('E-posta', p['email']),
        infoRow('Sehir', p['city']),
        infoRow('Vergi No', p['tax_number']),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.outlineVariant)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Bakiye', style: TextStyle(color: scheme.outline)),
                    Text(money(p['current_balance']),
                        style: Theme.of(context).textTheme.titleLarge),
                  ]),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Kredi limiti', style: TextStyle(color: scheme.outline)),
                    Text(money(p['credit_limit']),
                        style: Theme.of(context).textTheme.titleLarge),
                  ]),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: Text('Baglantilar (${state.contacts.length})',
                style: Theme.of(context).textTheme.titleSmall),
          ),
          TextButton.icon(
              onPressed: () => _openContact(context),
              icon: const Icon(Icons.person_add_alt_outlined),
              label: const Text('Ekle')),
        ]),
        if (state.contacts.isEmpty)
          Text('Baglanti yok', style: TextStyle(color: scheme.outline))
        else
          for (final ct in state.contacts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                ct['is_primary'] == true ? Icons.star : Icons.person_outline,
                color: ct['is_primary'] == true ? const Color(0xFFD97706) : null,
              ),
              title: Text((ct['name'] ?? '').toString()),
              subtitle: Text([
                if ((ct['title'] ?? '').toString().isNotEmpty) ct['title'],
                if ((ct['phone'] ?? '').toString().isNotEmpty) ct['phone'],
                if ((ct['email'] ?? '').toString().isNotEmpty) ct['email'],
              ].join('  ·  ')),
              trailing: const Icon(Icons.edit_outlined, size: 18),
              onTap: () => _openContact(context, contact: ct),
            ),
        const SizedBox(height: 20),
        Text('Cari ekstre (${state.ledger.length})',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (state.ledger.isEmpty)
          Text('Hareket yok', style: TextStyle(color: scheme.outline))
        else
          for (final e in state.ledger) _ledgerRow(context, e),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _ledgerRow(BuildContext context, Map<String, dynamic> e) {
    final debit = e['direction'] == 'debit';
    final amount = money(e['amount']);
    final date = (e['entry_date'] ?? '').toString().split('T').first;
    final color = debit ? const Color(0xFFDC2626) : const Color(0xFF059669);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(debit ? Icons.arrow_upward : Icons.arrow_downward, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${e['ref_type'] ?? 'Hareket'}${debit ? ' (Borc)' : ' (Alacak)'}'),
              Text(date, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${debit ? '+' : '-'}$amount', style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            Text('Bakiye: ${money(e['balance_after'])}',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
          ]),
        ],
      ),
    );
  }
}
