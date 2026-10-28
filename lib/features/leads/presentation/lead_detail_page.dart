import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../partners/partners_module.dart';
import '../data/lead_repository.dart';
import '../leads_module.dart';
import '../logic/lead_detail_cubit.dart';
import 'leads_list_page.dart' show leadStatusLabels;

class LeadDetailPage extends StatelessWidget {
  const LeadDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeadDetailCubit(LeadRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<LeadDetailCubit>().load(),
        child: _DetailView(id: id),
      ),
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
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu aday kalıcı olarak silinecek.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    if (!context.mounted) return;
    final err = await context.read<LeadDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.goLeads();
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
        content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Neden kaybedildi?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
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
        title: const Text('Partnere çevir'),
        content: const Text(
            'Bu aday yeni bir partner (müşteri) olarak oluşturulacak ve durumu "Kazanıldı" yapılacak.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Çevir')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final res = await context.read<LeadDetailCubit>().convert();
    if (!context.mounted) return;
    if (res.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.error!)));
    } else if (res.partnerId != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Partnere çevrildi')));
      context.goPartnerDetail('${res.partnerId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeadDetailCubit, LeadDetailState>(
      builder: (context, state) {
        final p = context.palette;
        final loaded = state.status == LeadDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, state.lead)),
                IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          LeadDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          LeadDetailStatus.error => Center(
              child: Text(state.error ?? 'Hata',
                  style: TextStyle(color: p.danger))),
          LeadDetailStatus.loaded => _content(context, state.lead),
        };
        if (isWide(context)) {
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.goLeads()),
                const SizedBox(width: 6),
                Text('Aday',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: p.onSurface)),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          body: Column(children: [
            PageActionBar(actions: actions),
            Expanded(child: body)
          ]),
        );
      },
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> l) {
    final p = context.palette;
    final wide = isWide(context);
    final st = (l['status'] ?? '').toString();
    final lat = _d(l['lat']);
    final lng = _d(l['lng']);

    final head = _header(context, l);
    final kpi = _kpiRow(context, l);
    final stageCard = _stageCard(context, l, st);
    final contactCard = _infoCard(context, 'İletişim & Bilgiler', [
      (
        'Ad Soyad',
        [l['first_name'], l['last_name']]
            .where((e) => (e ?? '').toString().isNotEmpty)
            .join(' ')
      ),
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
      (
        'Tahmini kapanış',
        (l['expected_close_date'] ?? '').toString().split('T').first
      ),
      if (st == 'lost') ('Kayıp nedeni', l['lost_reason']),
    ]);
    final addrCard = _infoCard(context, 'Adres', [
      ('Adres', l['address']),
      ('Şehir', l['city']),
      ('İlçe', l['district']),
    ]);
    final notesCard = (l['notes'] ?? '').toString().isEmpty
        ? null
        : _sectionCard(
            context,
            'Not',
            Text(l['notes'].toString(),
                style: TextStyle(
                    height: 1.5, fontSize: 13.5, color: p.onSurface)));
    final locCard = (lat != null && lng != null)
        ? _sectionCard(
            context,
            'Konum',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                decoration: BoxDecoration(
                  color: p.primaryTint,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: p.line2),
                ),
                padding: const EdgeInsets.all(10),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.location_on_outlined,
                            size: 20, color: p.primaryInk),
                        const SizedBox(width: 6),
                        Text(
                            '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.primaryInk)),
                      ]),
                      const SizedBox(height: 8),
                      LocationPreview(lat: lat, lng: lng),
                    ]),
              ),
            ]))
        : null;

    final mainCol = <Widget>[
      stageCard,
      const SizedBox(height: 12),
      contactCard,
      const SizedBox(height: 12),
      oppCard
    ];
    mainCol.addAll([const SizedBox(height: 12), addrCard]);
    if (locCard != null) mainCol.addAll([const SizedBox(height: 12), locCard]);
    if (notesCard != null) {
      mainCol.addAll([const SizedBox(height: 12), notesCard]);
    }

    final children = <Widget>[head];
    if (kpi != null) children.addAll([const SizedBox(height: 12), kpi]);
    children.add(const SizedBox(height: 12));

    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: mainCol)),
        const SizedBox(width: 16),
        SizedBox(width: 320, child: _stageCard(context, l, st)),
      ]));
      // On wide, the stage card already appears in the side column; drop from main.
      mainCol.removeAt(0);
      mainCol.removeAt(0);
    } else {
      children.addAll(mainCol);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 116),
      children: [
        Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(children: children)))
      ],
    );
  }

  // ---- header ----------------------------------------------------------------
  Widget _header(BuildContext context, Map<String, dynamic> l) {
    final p = context.palette;
    final st = (l['status'] ?? '').toString();
    final name = (l['name'] ?? '').toString();
    final subtitle = [l['first_name'], l['last_name']]
        .where((e) => (e ?? '').toString().isNotEmpty)
        .join(' ');
    return _bigCard(
      context,
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: p.line2),
          ),
          child: Text(_initials(name),
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: p.ink2)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            const SizedBox(height: 6),
            Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _statusChip(context, st),
                  if (subtitle.isNotEmpty)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.person_outline, size: 13, color: p.ink3),
                      const SizedBox(width: 4),
                      Text(subtitle,
                          style: TextStyle(fontSize: 12.5, color: p.ink3)),
                    ]),
                ]),
          ]),
        ),
      ]),
    );
  }

  // ---- KPI row ---------------------------------------------------------------
  Widget? _kpiRow(BuildContext context, Map<String, dynamic> l) {
    final hasValue = (l['estimated_value'] ?? '').toString().isNotEmpty;
    final hasProb = l['probability'] != null;
    if (!hasValue && !hasProb) return null;
    return Row(children: [
      _kpi(
          context,
          'Tahmini değer',
          hasValue
              ? money(l['estimated_value'],
                  currency: (l['currency'] ?? '').toString())
              : '—'),
      const SizedBox(width: 12),
      _kpi(context, 'Olasılık', '%${l['probability'] ?? 0}'),
    ]);
  }

  Widget _kpi(BuildContext context, String label, String value) {
    final p = context.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: p.ink3, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface,
                    letterSpacing: -.4)),
          ),
        ]),
      ),
    );
  }

  // ---- stage / convert -------------------------------------------------------
  Widget _stageCard(BuildContext context, Map<String, dynamic> l, String st) {
    final converted = (l['converted_customer_id'] ?? '').toString();
    return _bigCard(
      context,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(context, 'Aşamayı güncelle'),
        const SizedBox(height: 11),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in leadStatusLabels.entries)
            _stageBtn(context, e.value, st == e.key,
                () => st == e.key ? null : _changeStatus(context, e.key)),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: converted.isNotEmpty
              ? _secondaryButton(context, Icons.open_in_new, 'Partneri aç',
                  () => context.goPartnerDetail(converted))
              : _primaryButton(context, Icons.person_add_alt_1,
                  'Partner oluştur', () => _convert(context)),
        ),
      ]),
    );
  }

  Widget _stageBtn(
      BuildContext context, String label, bool selected, VoidCallback onTap) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? p.primary : p.line2),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : p.ink2)),
      ),
    );
  }

  Widget _primaryButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: p.primary, borderRadius: BorderRadius.circular(12)),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: Colors.white),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ]),
      ),
    );
  }

  Widget _secondaryButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.line2)),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: p.ink2),
              const SizedBox(width: 8),
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.ink2)),
            ]),
      ),
    );
  }

  // ---- cards -----------------------------------------------------------------
  Widget _bigCard(BuildContext context,
      {required Widget child, EdgeInsets? padding}) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      child: child,
    );
  }

  Widget _sectionLabel(BuildContext context, String t) {
    final p = context.palette;
    return Text(t.toUpperCase(),
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: p.ink3));
  }

  Widget _sectionCard(BuildContext context, String title, Widget child) {
    return _bigCard(
      context,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(context, title),
        const SizedBox(height: 11),
        child,
      ]),
    );
  }

  Widget _infoCard(
      BuildContext context, String title, List<(String, dynamic)> rows) {
    final p = context.palette;
    final visible =
        rows.where((r) => (r.$2 ?? '').toString().isNotEmpty).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return _sectionCard(
        context,
        title,
        Column(children: [
          for (int i = 0; i < visible.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: i == visible.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: p.line)),
              ),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(visible[i].$1,
                    style: TextStyle(color: p.ink3, fontSize: 13)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    visible[i].$2.toString(),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: p.onSurface),
                  ),
                ),
              ]),
            ),
        ]));
  }

  Widget _statusChip(BuildContext context, String st) {
    final p = context.palette;
    final label = leadStatusLabels[st] ?? st;
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
          color: p.primaryTint, borderRadius: BorderRadius.circular(999)),
      child: Text(label,
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800, color: p.primaryInk)),
    );
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final s = parts.first;
      return (s.length >= 2 ? s.substring(0, 2) : s).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  double? _d(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
