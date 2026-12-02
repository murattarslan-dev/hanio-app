import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../survey/presentation/widgets/visit_survey_section.dart';
import '../data/visit_repository.dart';
import '../logic/visit_detail_cubit.dart';
import '../logic/visit_rules.dart';
import '../visits_module.dart';
import 'widgets/check_out_dialog.dart';
import '../../../l10n/l10n.dart';
import 'visit_labels.dart';

class VisitDetailPage extends StatelessWidget {
  const VisitDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VisitDetailCubit(VisitRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<VisitDetailCubit>().load(silent: true),
        child: _DetailView(id: id),
      ),
    );
  }
}

class _DetailView extends StatefulWidget {
  const _DetailView({required this.id});
  final String id;

  @override
  State<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<_DetailView> {
  String get id => widget.id;
  final _survey = VisitSurveyController();
  bool _busy = false;

  void _snack(BuildContext context, String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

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
    if (context.mounted) context.read<VisitDetailCubit>().load(silent: true);
  }

  Future<void> _delete(BuildContext context) async {
    if (_busy) return;
    final ok = await confirmAction(context,
        title: context.l10n.visitsDeleteConfirmTitle,
        message: context.l10n.visitsDeleteConfirmMessage,
        confirmLabel: context.l10n.visitsDelete);
    if (!ok || !context.mounted) return;
    final cubit = context.read<VisitDetailCubit>();
    setState(() => _busy = true);
    final err = await cubit.remove();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!context.mounted) return;
    if (err == null) {
      context.goVisits();
    } else {
      _snack(context, err);
    }
  }

  /// Cikis anket yanitlarini kilitler: once zorunlu sorular denetlenir ve
  /// kaydedilmemis yanitlar kaydedilir, sonra cikis diyalogu acilir.
  Future<void> _checkOut(BuildContext context) async {
    if (_busy) return;
    final cubit = context.read<VisitDetailCubit>();
    if (_survey.hasQuestions) {
      if (_survey.missingRequired().isNotEmpty) {
        _snack(context, context.l10n.visitsCheckOutSurveyRequired);
        return;
      }
      if (_survey.dirty) {
        setState(() => _busy = true);
        final err = await _survey.save();
        if (!mounted) return;
        setState(() => _busy = false);
        if (err != null) {
          if (context.mounted) {
            _snack(context, context.l10n.visitsSurveySaveError(err));
          }
          return;
        }
      }
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CheckOutDialog(onSubmit: cubit.checkOut));
    if (ok == true && context.mounted) {
      _snack(context, context.l10n.visitsClosed);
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
                    tooltip: context.l10n.visitsEdit,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed:
                        _busy ? null : () => _edit(context, state.visit)),
                IconButton(
                    tooltip: context.l10n.visitsDelete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _busy ? null : () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          VisitDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          VisitDetailStatus.error => HanioError(
              message: state.error,
              onRetry: context.read<VisitDetailCubit>().load),
          VisitDetailStatus.loaded => _content(context, state),
        };
        final cust =
            state.names[(state.visit['customer_id'] ?? '').toString()] ?? '';
        final title = loaded
            ? (cust.isEmpty
                ? context.l10n.visitsDetailTitle
                : context.l10n.visitsDetailTitleWithCustomer(cust))
            : null;
        if (isWide(context)) {
          return ShellTitle(
              title: title,
              child: Column(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                      color: p.surface,
                      border: Border(bottom: BorderSide(color: p.line))),
                  child: Row(children: [
                    IconButton(
                        tooltip: context.l10n.visitsBack,
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => context.goVisits()),
                    const SizedBox(width: 6),
                    Text(context.l10n.visitsDetailTitle,
                        style: context.type.kpi),
                    const Spacer(),
                    ...actions,
                  ]),
                ),
                Expanded(child: body),
              ]));
        }
        return ShellTitle(
          title: title,
          child: Scaffold(
            body: Column(children: [
              PageActionBar(actions: actions),
              Expanded(child: body)
            ]),
          ),
        );
      },
    );
  }

  String _dt(dynamic x) => dateTimeText(x);

  Widget _content(BuildContext context, VisitDetailState state) {
    final p = context.palette;
    final wide = isWide(context);
    final v = state.visit;
    final open = (v['check_out_at'] ?? '').toString().isEmpty;
    final cust = state.names[(v['customer_id'] ?? '').toString()] ?? '';
    final typeLabel =
        visitTypeLabel(context.l10n, (v['type'] ?? '').toString()) ??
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
              cust.isEmpty ? context.l10n.visitsDetailTitle : cust,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.subtitle,
            ),
            if (subtitleParts.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption,
              ),
            ],
          ]),
        ),
        const SizedBox(width: 10),
        open
            ? _chip(
                context, context.l10n.visitsStatusOpen, p.accentBg, p.accentInk)
            : _chip(context, context.l10n.visitsStatusClosed, p.primaryTint,
                p.primaryInk),
      ]),
    );

    final l = context.l10n;
    final infoCard = _infoCard(context, l.visitsSummaryTitle, [
      (l.visitsFieldPurpose, v['purpose']),
      (l.visitsFieldPlanned, visitPlannedText(v)),
      (l.visitsFieldCheckIn, _dt(v['check_in_at'])),
      (l.visitsFieldCheckOut, _dt(v['check_out_at'])),
      (l.visitsFieldDuration, v['duration_min']),
      (l.visitsFieldOutcome, v['outcome']),
      (l.visitsFieldNextAction, v['next_action']),
    ]);
    final notesCard = (v['notes'] ?? '').toString().isEmpty
        ? null
        : _card(context,
            title: l.visitsFieldNote,
            child: Text(v['notes'].toString(),
                style: context.type.body.copyWith(height: 1.5)));
    // Soru yoksa kart hic cizilmez.
    final surveyCard = VisitSurveySection(
        visitId: id,
        editable: open,
        controller: _survey,
        frame: (child) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child:
                  _card(context, title: l.visitsSurveyCardTitle, child: child),
            ));
    final locCards = <Widget>[];
    if (ciLat != null && ciLng != null) {
      locCards.add(_card(context,
          title: l.visitsCheckInLocation,
          child: LocationPreview(lat: ciLat, lng: ciLng, height: 140)));
    }
    if (coLat != null && coLng != null) {
      locCards.add(_card(context,
          title: l.visitsCheckOutLocation,
          child: LocationPreview(lat: coLat, lng: coLng, height: 140)));
    }

    // Durum / eylem blogu: acikken cikis, kapaliyken tamamlandi bandi.
    final Widget actionBlock = open
        ? SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _checkOut(context),
              icon: _busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: p.onPrimary))
                  : const Icon(Icons.logout, size: 18),
              label: Text(l.visitsCheckOutButton,
                  style: context.type.title.copyWith(color: p.onPrimary)),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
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
                      Text(l.visitsCompletedTitle,
                          style: context.type.body.copyWith(
                              fontWeight: FontWeight.w800,
                              color: p.primaryInk)),
                      const SizedBox(height: 2),
                      Text(l.visitsCompletedSubtitle,
                          style: context.type.caption),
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
      mainCol.addAll([lc, const SizedBox(height: 12)]);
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
      children.add(actionBlock);
    }

    return RefreshIndicator(
      onRefresh: () => context.read<VisitDetailCubit>().load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 116),
        children: [
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(children: children))),
        ],
      ),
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
          style: context.type.caption
              .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6),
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
                        style: context.type.bodySm.copyWith(color: p.ink3))),
                Expanded(
                    child: Text(visible[i].$2.toString(),
                        style: context.type.bodySm.copyWith(
                            fontWeight: FontWeight.w600, color: p.onSurface))),
              ]),
            ),
        ]));
  }

  Widget _chip(BuildContext context, String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      );

  double? _d(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
