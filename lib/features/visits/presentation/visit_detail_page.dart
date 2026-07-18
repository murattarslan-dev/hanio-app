import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/location_picker.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../survey/presentation/widgets/visit_survey_section.dart';
import '../data/visit_repository.dart';
import '../logic/visit_detail_cubit.dart';
import 'widgets/check_out_dialog.dart';

const _typeLabels = {'planned': 'Planli', 'unplanned': 'Plansiz'};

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
    await openCrudForm(
      context,
      config: cfg,
      initial: visit,
      onSave: (b) async {
        try {
          await repo.update(id, b);
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
    );
    if (context.mounted) context.read<VisitDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu ziyaret kalici olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
    final body = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const CheckOutDialog(),
    );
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
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ziyaret'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/visits')),
            actions: loaded
                ? [
                    IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, state.visit)),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
                  ]
                : null,
          ),
          body: switch (state.status) {
            VisitDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            VisitDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            VisitDetailStatus.loaded => _body(context, state),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, VisitDetailState state) {
    final v = state.visit;
    final scheme = Theme.of(context).colorScheme;
    final open = (v['check_out_at'] ?? '').toString().isEmpty;
    final cust = state.names[(v['customer_id'] ?? '').toString()] ?? '';
    final ciLat = _d(v['check_in_lat']);
    final ciLng = _d(v['check_in_lng']);
    final coLat = _d(v['check_out_lat']);
    final coLng = _d(v['check_out_lng']);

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

    String dt(dynamic x) {
      final s = (x ?? '').toString().replaceFirst('T', ' ');
      return s.length >= 16 ? s.substring(0, 16) : s;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(cust.isEmpty ? 'Ziyaret' : cust, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          Chip(label: Text(_typeLabels[(v['type'] ?? '').toString()] ?? (v['type'] ?? '').toString())),
          Chip(
            label: Text(open ? 'Acik' : 'Kapali'),
            backgroundColor: (open ? const Color(0xFFEA580C) : const Color(0xFF059669))
                .withValues(alpha: 0.12),
            side: BorderSide.none,
          ),
        ]),
        const SizedBox(height: 16),
        if (open)
          FilledButton.icon(
            onPressed: () => _checkOut(context),
            icon: const Icon(Icons.logout),
            label: const Text('Cikis yap (check-out)'),
          ),
        const SizedBox(height: 12),
        infoRow('Amac', v['purpose']),
        infoRow('Giris', dt(v['check_in_at'])),
        infoRow('Cikis', dt(v['check_out_at'])),
        infoRow('Sure (dk)', v['duration_min']),
        infoRow('Sonuc', v['outcome']),
        infoRow('Sonraki adim', v['next_action']),
        if ((v['notes'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Not', style: TextStyle(color: scheme.outline)),
          Text(v['notes'].toString()),
        ],
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),
        VisitSurveySection(visitId: id, editable: open),
        if (ciLat != null && ciLng != null) ...[
          const SizedBox(height: 16),
          Text('Giris konumu', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          LocationPreview(lat: ciLat, lng: ciLng, height: 140),
        ],
        if (coLat != null && coLng != null) ...[
          const SizedBox(height: 16),
          Text('Cikis konumu', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          LocationPreview(lat: coLat, lng: coLng, height: 140),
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
