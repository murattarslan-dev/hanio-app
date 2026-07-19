import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../../../core/widgets/location_picker.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/lead_repository.dart';
import '../logic/lead_detail_cubit.dart';
import 'leads_list_page.dart' show leadStatusLabels, leadStatusColors;

const _red = Color(0xFFDC2626);
const _green = Color(0xFF059669);
const _blue = Color(0xFF2563EB);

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
    await openCrudForm(context, config: cfg, initial: lead, onSave: (b) async {
      try {
        await repo.update(id, b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    });
    if (context.mounted) context.read<LeadDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu aday kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
      if (lostReason == null) return;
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
        title: const Text('Kayıp nedeni'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Neden kaybedildi?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Kaydet')),
        ],
      ),
    );
  }

  Future<void> _convert(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Partnere çevir'),
        content: const Text('Bu aday yeni bir partner (müşteri) olarak oluşturulacak ve durumu "Kazanıldı" yapılacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çevir')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final res = await context.read<LeadDetailCubit>().convert();
    if (!context.mounted) return;
    if (res.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.error!)));
    } else if (res.partnerId != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Partnere çevrildi')));
      context.go('/m/customers/${res.partnerId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeadDetailCubit, LeadDetailState>(
      builder: (context, state) {
        final loaded = state.status == LeadDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, state.lead)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          LeadDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          LeadDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          LeadDetailStatus.loaded => _content(context, state.lead),
        };
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/leads')),
                const SizedBox(width: 6),
                Text('Aday', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Aday'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/leads')), actions: actions),
          body: body,
        );
      },
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> l) {
    final wide = isWide(context);
    final st = (l['status'] ?? '').toString();
    final lat = _d(l['lat']);
    final lng = _d(l['lng']);

    final kpi = Row(children: [
      _kpi(context, 'Tahmini değer', money(l['estimated_value'], currency: (l['currency'] ?? '').toString()), _green),
      const SizedBox(width: 10),
      _kpi(context, 'Olasılık', '%${l['probability'] ?? 0}', _blue),
    ]);
    final statusCard = _card(context, title: 'Durum', child: Wrap(spacing: 8, runSpacing: 8, children: [
      for (final e in leadStatusLabels.entries)
        ChoiceChip(label: Text(e.value), selected: st == e.key, onSelected: (_) => st == e.key ? null : _changeStatus(context, e.key)),
    ]));
    final contactCard = _infoCard(context, 'İletişim', [
      ('Ad Soyad', [l['first_name'], l['last_name']].where((e) => (e ?? '').toString().isNotEmpty).join(' ')),
      ('Firma', l['company_name']),
      ('Telefon', l['phone']),
      ('Telefon 2', l['phone2']),
      ('WhatsApp', l['whatsapp']),
      ('E-posta', l['email']),
    ]);
    final oppCard = _infoCard(context, 'Fırsat', [
      ('Kaynak', l['source']),
      ('Mecra', l['medium']),
      ('Kampanya', l['campaign']),
      ('Tahmini kapanış', (l['expected_close_date'] ?? '').toString().split('T').first),
      if (st == 'lost') ('Kayıp nedeni', l['lost_reason']),
    ]);
    final addrCard = _infoCard(context, 'Adres', [
      ('Adres', l['address']),
      ('Şehir', l['city']),
      ('İlçe', l['district']),
    ]);
    final notesCard = (l['notes'] ?? '').toString().isEmpty ? null : _card(context, title: 'Not', child: Text(l['notes'].toString(), style: const TextStyle(height: 1.5)));
    final locCard = (lat != null && lng != null)
        ? _card(context, title: 'Konum', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
            const SizedBox(height: 8),
            LocationPreview(lat: lat, lng: lng),
          ]))
        : null;

    final head = _header(context, l);
    final convert = _convertCard(context, l);

    final mainCol = <Widget>[statusCard, const SizedBox(height: 16), contactCard, const SizedBox(height: 16), oppCard];
    if (addrCard != null) mainCol.addAll([const SizedBox(height: 16), addrCard]);
    if (locCard != null) mainCol.addAll([const SizedBox(height: 16), locCard]);
    if (notesCard != null) mainCol.addAll([const SizedBox(height: 16), notesCard]);

    final children = <Widget>[head, const SizedBox(height: 16), kpi, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: mainCol)),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: convert),
      ]));
    } else {
      children.add(convert);
      children.add(const SizedBox(height: 16));
      children.addAll(mainCol);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: children)))],
    );
  }

  Widget _header(BuildContext context, Map<String, dynamic> l) {
    final scheme = Theme.of(context).colorScheme;
    final st = (l['status'] ?? '').toString();
    final color = leadStatusColors[st] ?? scheme.outline;
    return Row(children: [
      CircleAvatar(radius: 26, backgroundColor: color.withValues(alpha: .15), child: Icon(Icons.person_outline, color: color, size: 26)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((l['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          _tag(leadStatusLabels[st] ?? st, color),
          if ((l['source'] ?? '').toString().isNotEmpty) _tag(l['source'].toString(), const Color(0xFF6B7B75)),
        ]),
      ])),
    ]);
  }

  Widget _convertCard(BuildContext context, Map<String, dynamic> l) {
    final converted = (l['converted_customer_id'] ?? '').toString();
    return _card(context, title: 'Dönüşüm', child: SizedBox(
      width: double.infinity,
      child: converted.isNotEmpty
          ? FilledButton.tonalIcon(onPressed: () => context.go('/m/customers/$converted'), icon: const Icon(Icons.open_in_new), label: const Text('Partneri aç'))
          : FilledButton.icon(onPressed: () => _convert(context), icon: const Icon(Icons.person_add_alt_1), label: const Text('Partnere çevir')),
    ));
  }

  Widget _kpi(BuildContext context, String l, String v, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c, letterSpacing: -.4))),
          ]),
        ),
      );

  Widget _card(BuildContext context, {required String title, required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _infoCard(BuildContext context, String title, List<(String, dynamic)> rows) {
    final scheme = Theme.of(context).colorScheme;
    final visible = rows.where((r) => (r.$2 ?? '').toString().isNotEmpty).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return _card(context, title: title, child: Column(children: [
      for (final r in visible)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 120, child: Text(r.$1, style: TextStyle(color: scheme.outline, fontSize: 13))),
            Expanded(child: Text(r.$2.toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
        ),
    ]));
  }

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      );

  double? _d(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
