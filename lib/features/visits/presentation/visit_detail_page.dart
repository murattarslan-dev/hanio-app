import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../survey/presentation/widgets/visit_survey_section.dart';
import '../data/visit_repository.dart';
import '../logic/visit_detail_cubit.dart';
import '../visits_module.dart';
import 'widgets/check_out_dialog.dart';

const _typeLabels = {'planned': 'Planlı', 'unplanned': 'Plansız'};

class VisitDetailPage extends StatelessWidget {
  const VisitDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VisitDetailCubit(VisitRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<VisitDetailCubit>().load(),
        child: _DetailView(id: id),
      ),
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
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu ziyaret kalıcı olarak silinecek.'),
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
    final err = await context.read<VisitDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.goVisits();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _checkOut(BuildContext context) async {
    final body = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => const CheckOutDialog());
    if (body == null || !context.mounted) return;
    final err = await context.read<VisitDetailCubit>().checkOut(body);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<VisitDetailCubit, VisitDetailState>(
      builder: (context, state) {
        final loaded = state.status == VisitDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, state.visit)),
                IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          VisitDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          VisitDetailStatus.error => Center(
              child: Text(state.error ?? 'Hata',
                  style: TextStyle(color: p.danger))),
          VisitDetailStatus.loaded => _content(context, state),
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
                    onPressed: () => context.goVisits()),
                const SizedBox(width: 6),
                Text('Ziyaret',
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

  String _dt(dynamic x) {
    final s = (x ?? '').toString().replaceFirst('T', ' ');
    return s.length >= 16 ? s.substring(0, 16) : s;
  }

  Widget _content(BuildContext context, VisitDetailState state) {
    final p = context.palette;
    final wide = isWide(context);
    final v = state.visit;
    final open = (v['check_out_at'] ?? '').toString().isEmpty;
    final cust = state.names[(v['customer_id'] ?? '').toString()] ?? '';
    final typeLabel = _typeLabels[(v['type'] ?? '').toString()] ??
        (v['type'] ?? '').toString();
    final subtitleParts = [
      if (typeLabel.toString().isNotEmpty) typeLabel.toString(),
      if (_dt(v['check_in_at']).isNotEmpty) _dt(v['check_in_at']),
    ];
    final ciLat = _d(v['check_in_lat']);
    final ciLng = _d(v['check_in_lng']);
    final coLat = _d(v['check_out_lat']);
    final coLng = _d(v['check_out_lng']);

    // Baslik karti: avatar + ad + (tip · giris tarihi) + durum cipi.
    final head = Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(14)),
          child:
              Icon(Icons.location_on_outlined, color: p.primaryInk, size: 23),
        ),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              cust.isEmpty ? 'Ziyaret' : cust,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface),
            ),
            if (subtitleParts.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.ink3),
              ),
            ],
          ]),
        ),
        const SizedBox(width: 10),
        open
            ? _chip(context, 'Açık', p.accentBg, p.accentInk)
            : _chip(context, 'Kapalı', p.primaryTint, p.primaryInk),
      ]),
    );

    final infoCard = _infoCard(context, 'Ziyaret Özeti', [
      ('Amaç', v['purpose']),
      ('Giriş', _dt(v['check_in_at'])),
      ('Çıkış', _dt(v['check_out_at'])),
      ('Süre (dk)', v['duration_min']),
      ('Sonuç', v['outcome']),
      ('Sonraki adım', v['next_action']),
    ]);
    final notesCard = (v['notes'] ?? '').toString().isEmpty
        ? null
        : _card(context,
            title: 'Not',
            child: Text(v['notes'].toString(),
                style:
                    TextStyle(height: 1.5, fontSize: 14, color: p.onSurface)));
    final surveyCard = _card(context,
        title: 'Anket Soruları',
        child: VisitSurveySection(visitId: id, editable: open));
    final locCards = <Widget>[];
    if (ciLat != null && ciLng != null) {
      locCards.add(_card(context,
          title: 'Giriş konumu',
          child: LocationPreview(lat: ciLat, lng: ciLng, height: 140)));
    }
    if (coLat != null && coLng != null) {
      locCards.add(_card(context,
          title: 'Çıkış konumu',
          child: LocationPreview(lat: coLat, lng: coLng, height: 140)));
    }

    // Durum / eylem blogu: acikken cikis, kapaliyken tamamlandi bandi.
    final Widget actionBlock = open
        ? SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _checkOut(context),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Çıkış yap',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          )
        : Container(
            decoration: BoxDecoration(
              color: p.primaryTint,
              border: Border.all(color: p.primary),
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Icon(Icons.check_circle_outline, color: p.primaryInk, size: 20),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ziyaret tamamlandı',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: p.primaryInk)),
                      const SizedBox(height: 2),
                      Text('Yanıtlar kilitlendi.',
                          style: TextStyle(fontSize: 12, color: p.ink3)),
                    ]),
              ),
            ]),
          );

    final mainCol = <Widget>[
      if (infoCard is! SizedBox) ...[infoCard, const SizedBox(height: 12)]
    ];
    if (notesCard != null) {
      mainCol.addAll([notesCard, const SizedBox(height: 12)]);
    }
    mainCol.add(surveyCard);
    for (final lc in locCards) {
      mainCol.addAll([const SizedBox(height: 12), lc]);
    }

    final children = <Widget>[head, const SizedBox(height: 12)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: mainCol)),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: actionBlock),
      ]));
    } else {
      children.addAll(mainCol);
      children.add(const SizedBox(height: 12));
      children.add(actionBlock);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 116),
      children: [
        Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(children: children))),
      ],
    );
  }

  Widget _card(BuildContext context,
      {required String title, required Widget child}) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: p.ink3),
        ),
        const SizedBox(height: 12),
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
    return _card(context,
        title: title,
        child: Column(children: [
          for (var i = 0; i < visible.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 7, bottom: 7),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 120,
                    child: Text(visible[i].$1,
                        style: TextStyle(color: p.ink3, fontSize: 13))),
                Expanded(
                    child: Text(visible[i].$2.toString(),
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: p.onSurface))),
              ]),
            ),
        ]));
  }

  Widget _chip(BuildContext context, String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
      );

  double? _d(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
