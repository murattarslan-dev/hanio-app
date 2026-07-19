import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/widgets/location_picker.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../survey/presentation/widgets/visit_survey_section.dart';
import '../data/visit_repository.dart';
import '../logic/visit_detail_cubit.dart';
import 'widgets/check_out_dialog.dart';

const _open = Color(0xFFEA580C);
const _closed = Color(0xFF059669);
const _red = Color(0xFFDC2626);
const _typeLabels = {'planned': 'Planlı', 'unplanned': 'Plansız'};

class VisitDetailPage extends StatelessWidget {
  const VisitDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VisitDetailCubit(VisitRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  Future<void> _edit(BuildContext context, Map<String, dynamic> visit) async {
    final cfg = moduleByKey('visits')!;
    final repo = VisitRepository();
    await openCrudForm(context, config: cfg, initial: visit, onSave: (b) async {
      try {
        await repo.update(id, b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    });
    if (context.mounted) context.read<VisitDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu ziyaret kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<VisitDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.go('/m/visits');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _checkOut(BuildContext context) async {
    final body = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const CheckOutDialog());
    if (body == null || !context.mounted) return;
    final err = await context.read<VisitDetailCubit>().checkOut(body);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VisitDetailCubit, VisitDetailState>(
      builder: (context, state) {
        final loaded = state.status == VisitDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, state.visit)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          VisitDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          VisitDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          VisitDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/visits')),
                const SizedBox(width: 6),
                Text('Ziyaret', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Ziyaret'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/visits')), actions: actions),
          body: body,
        );
      },
    );
  }

  String _dt(dynamic x) {
    final s = (x ?? '').toString().replaceFirst('T', ' ');
    return s.length >= 16 ? s.substring(0, 16) : s;
  }

  Widget _content(BuildContext context, VisitDetailState state) {
    final wide = isWide(context);
    final v = state.visit;
    final open = (v['check_out_at'] ?? '').toString().isEmpty;
    final color = open ? _open : _closed;
    final cust = state.names[(v['customer_id'] ?? '').toString()] ?? '';
    final ciLat = _d(v['check_in_lat']);
    final ciLng = _d(v['check_in_lng']);
    final coLat = _d(v['check_out_lat']);
    final coLng = _d(v['check_out_lng']);

    final head = Row(children: [
      CircleAvatar(radius: 26, backgroundColor: color.withValues(alpha: .15), child: Icon(Icons.location_on_outlined, color: color, size: 26)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(cust.isEmpty ? 'Ziyaret' : cust, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          _tag(open ? 'Açık' : 'Kapalı', color),
          _tag(_typeLabels[(v['type'] ?? '').toString()] ?? (v['type'] ?? '').toString(), const Color(0xFF6B7B75)),
        ]),
      ])),
    ]);

    final infoCard = _infoCard(context, 'Ziyaret', [
      ('Amaç', v['purpose']),
      ('Giriş', _dt(v['check_in_at'])),
      ('Çıkış', _dt(v['check_out_at'])),
      ('Süre (dk)', v['duration_min']),
      ('Sonuç', v['outcome']),
      ('Sonraki adım', v['next_action']),
    ]);
    final notesCard = (v['notes'] ?? '').toString().isEmpty ? null : _card(context, title: 'Not', child: Text(v['notes'].toString(), style: const TextStyle(height: 1.5)));
    final surveyCard = _card(context, title: 'Anket', child: VisitSurveySection(visitId: id, editable: open));
    final locCards = <Widget>[];
    if (ciLat != null && ciLng != null) {
      locCards.add(_card(context, title: 'Giriş konumu', child: LocationPreview(lat: ciLat, lng: ciLng, height: 140)));
    }
    if (coLat != null && coLng != null) {
      locCards.add(_card(context, title: 'Çıkış konumu', child: LocationPreview(lat: coLat, lng: coLng, height: 140)));
    }

    final actionCard = _card(context, title: 'Durum', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (open)
        FilledButton.icon(onPressed: () => _checkOut(context), icon: const Icon(Icons.logout), label: const Text('Çıkış yap'))
      else
        Row(children: [Icon(Icons.check_circle, color: _closed, size: 18), const SizedBox(width: 8), const Text('Ziyaret tamamlandı')]),
    ]));

    final mainCol = <Widget>[infoCard];
    if (notesCard != null) mainCol.addAll([const SizedBox(height: 16), notesCard]);
    mainCol.addAll([const SizedBox(height: 16), surveyCard]);
    for (final lc in locCards) {
      mainCol.addAll([const SizedBox(height: 16), lc]);
    }

    final children = <Widget>[head, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: mainCol)),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: actionCard),
      ]));
    } else {
      children.add(actionCard);
      children.add(const SizedBox(height: 16));
      children.addAll(mainCol);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: children)))],
    );
  }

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
