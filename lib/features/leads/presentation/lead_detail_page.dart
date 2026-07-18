import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/location_picker.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/lead_repository.dart';
import '../logic/lead_detail_cubit.dart';
import 'leads_list_page.dart' show leadStatusLabels, leadStatusColors;

class LeadDetailPage extends StatelessWidget {
  const LeadDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeadDetailCubit(LeadRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  Future<void> _edit(BuildContext context, Map<String, dynamic> lead) async {
    final cfg = moduleByKey('leads')!;
    final repo = LeadRepository();
    await openCrudForm(
      context,
      config: cfg,
      initial: lead,
      onSave: (b) async {
        try {
          await repo.update(id, b);
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
    );
    if (context.mounted) context.read<LeadDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu aday kalici olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<LeadDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.go('/m/leads');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _changeStatus(BuildContext context, String status) async {
    final cubit = context.read<LeadDetailCubit>();
    String? lostReason;
    if (status == 'lost') {
      lostReason = await _askLostReason(context);
      if (lostReason == null) return; // iptal
    }
    final err = await cubit.setStatus(status, lostReason: lostReason);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<String?> _askLostReason(BuildContext context) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kayip nedeni'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Neden kaybedildi?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgec')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Kaydet')),
        ],
      ),
    );
  }

  Future<void> _convert(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Partnere cevir'),
        content: const Text(
            'Bu aday yeni bir partner (musteri) olarak olusturulacak ve durumu "Kazanildi" yapilacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cevir')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final res = await context.read<LeadDetailCubit>().convert();
    if (!context.mounted) return;
    if (res.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.error!)));
    } else if (res.partnerId != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Partnere cevrildi')));
      context.go('/m/customers/${res.partnerId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeadDetailCubit, LeadDetailState>(
      builder: (context, state) {
        final loaded = state.status == LeadDetailStatus.loaded;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Aday'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/leads')),
            actions: loaded
                ? [
                    IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, state.lead)),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
                  ]
                : null,
          ),
          body: switch (state.status) {
            LeadDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            LeadDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            LeadDetailStatus.loaded => _body(context, state.lead),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> l) {
    final scheme = Theme.of(context).colorScheme;
    final st = (l['status'] ?? '').toString();
    final stColor = leadStatusColors[st] ?? scheme.outline;
    final lat = _d(l['lat']);
    final lng = _d(l['lng']);
    final converted = (l['converted_customer_id'] ?? '').toString();

    Widget infoRow(String label, dynamic value) {
      if ((value ?? '').toString().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(label, style: TextStyle(color: scheme.outline))),
          Expanded(child: Text(value.toString())),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text((l['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Chip(
            label: Text(leadStatusLabels[st] ?? st, style: TextStyle(color: stColor)),
            backgroundColor: stColor.withValues(alpha: 0.12),
            side: BorderSide.none,
          ),
          if ((l['source'] ?? '').toString().isNotEmpty) Chip(label: Text(l['source'].toString())),
        ]),
        const SizedBox(height: 16),

        // Deger / olasilik
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.outlineVariant)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Tahmini deger', style: TextStyle(color: scheme.outline)),
                  Text(money(l['estimated_value'], currency: (l['currency'] ?? '').toString()),
                      style: Theme.of(context).textTheme.titleLarge),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Olasilik', style: TextStyle(color: scheme.outline)),
                  Text('%${l['probability'] ?? 0}',
                      style: Theme.of(context).textTheme.titleLarge),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),

        // Durum degistir
        Text('Durum', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in leadStatusLabels.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: st == e.key,
              onSelected: (_) => st == e.key ? null : _changeStatus(context, e.key),
            ),
        ]),
        const SizedBox(height: 16),

        // Partnere cevir / cevrilmis
        if (converted.isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: () => context.go('/m/customers/$converted'),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Partneri ac'),
          )
        else
          FilledButton.icon(
            onPressed: () => _convert(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Partnere cevir'),
          ),
        const SizedBox(height: 20),

        // Bilgiler
        infoRow('Ad Soyad', [l['first_name'], l['last_name']].where((e) => (e ?? '').toString().isNotEmpty).join(' ')),
        infoRow('Firma', l['company_name']),
        infoRow('Telefon', l['phone']),
        infoRow('Telefon 2', l['phone2']),
        infoRow('WhatsApp', l['whatsapp']),
        infoRow('E-posta', l['email']),
        infoRow('Kaynak', l['source']),
        infoRow('Mecra', l['medium']),
        infoRow('Kampanya', l['campaign']),
        infoRow('Tahmini kapanis', (l['expected_close_date'] ?? '').toString().split('T').first),
        infoRow('Adres', l['address']),
        infoRow('Sehir', l['city']),
        infoRow('Ilce', l['district']),
        if (st == 'lost') infoRow('Kayip nedeni', l['lost_reason']),
        if ((l['notes'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Not', style: TextStyle(color: scheme.outline)),
          Text(l['notes'].toString()),
        ],

        // Konum
        if (lat != null && lng != null) ...[
          const SizedBox(height: 16),
          Row(children: [
            Text('Konum', style: Theme.of(context).textTheme.titleSmall),
            const Spacer(),
            Text('${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                style: TextStyle(fontSize: 12, color: scheme.outline)),
          ]),
          const SizedBox(height: 8),
          LocationPreview(lat: lat, lng: lng),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  double? _d(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
