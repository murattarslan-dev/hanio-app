import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../../l10n/l10n.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../partners/partners_module.dart';
import '../data/lead_repository.dart';
import '../leads_module.dart';
import '../logic/lead_detail_cubit.dart';
import '../logic/lead_rules.dart';
import 'leads_list_page.dart' show leadStatusChip;

class LeadDetailPage extends StatelessWidget {
  const LeadDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeadDetailCubit(LeadRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<LeadDetailCubit>().load(silent: true),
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

  /// Asama / partnere cevirme / silme istegi surerken diger eylemler kilitli.
  bool _busy = false;

  Future<T> _lock<T>(Future<T> Function() run) async {
    setState(() => _busy = true);
    try {
      return await run();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(BuildContext context, String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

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
    if (context.mounted) context.read<LeadDetailCubit>().load(silent: true);
  }

  Future<void> _delete(BuildContext context) async {
    if (_busy) return;
    final ok = await confirmAction(context,
        title: context.l10n.leadsDeleteTitle,
        message: context.l10n.leadsDeleteMessage,
        confirmLabel: context.l10n.leadsDelete);
    if (!ok || !context.mounted) return;
    final cubit = context.read<LeadDetailCubit>();
    final err = await _lock(cubit.remove);
    if (!context.mounted) return;
    if (err == null) {
      context.goLeads();
    } else {
      _snack(context, err);
    }
  }

  Future<void> _changeStatus(BuildContext context, String status) async {
    if (_busy) return;
    final cubit = context.read<LeadDetailCubit>();
    String? lostReason;
    if (status == 'lost') {
      lostReason = await _askLostReason(context);
      if (lostReason == null) return;
    }
    final err =
        await _lock(() => cubit.setStatus(status, lostReason: lostReason));
    if (err != null && context.mounted) _snack(context, err);
  }

  /// Kayip nedeni zorunlu: bos birakilirsa alan altinda hata gosterilir.
  Future<String?> _askLostReason(BuildContext context) async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    void submit(BuildContext ctx) {
      if (formKey.currentState!.validate()) {
        Navigator.pop(ctx, ctrl.text.trim());
      }
    }

    final t = context.l10n;
    final r = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(t.leadsLostReasonTitle),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            maxLength: 255,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
                labelText: t.leadsLostReasonLabel,
                hintText: t.leadsLostReasonHint),
            validator: (v) =>
                requiredText(v, message: t.leadsLostReasonRequired),
            onFieldSubmitted: (_) => submit(ctx),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t.commonCancelForm)),
          FilledButton(
              onPressed: () => submit(ctx), child: Text(t.leadsMarkLost)),
        ],
      ),
    );
    ctrl.dispose();
    return r;
  }

  Future<void> _convert(BuildContext context) async {
    if (_busy) return;
    final ok = await confirmAction(context,
        title: context.l10n.leadsConvertTitle,
        message: context.l10n.leadsConvertMessage,
        confirmLabel: context.l10n.leadsConvert,
        destructive: false);
    if (!ok || !context.mounted) return;
    final cubit = context.read<LeadDetailCubit>();
    final res = await _lock(cubit.convert);
    if (!context.mounted) return;
    if (res.error != null) {
      _snack(context, res.error!);
    } else if (res.partnerId != null) {
      _snack(context, context.l10n.leadsConverted);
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
                    tooltip: context.l10n.leadsEdit,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: _busy ? null : () => _edit(context, state.lead)),
                IconButton(
                    tooltip: context.l10n.leadsDelete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _busy ? null : () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          LeadDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          LeadDetailStatus.error => HanioError(
              message: state.error,
              onRetry: context.read<LeadDetailCubit>().load),
          LeadDetailStatus.loaded => _content(context, state.lead),
        };
        final title = loaded ? (state.lead['name'] ?? '').toString() : null;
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
                        tooltip: context.l10n.leadsBack,
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => context.goLeads()),
                    const SizedBox(width: 6),
                    Text(context.l10n.leadsDetailTitle,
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

  Widget _content(BuildContext context, Map<String, dynamic> l) {
    final p = context.palette;
    final wide = isWide(context);
    final st = (l['status'] ?? '').toString();
    final lat = _d(l['lat']);
    final lng = _d(l['lng']);
    final t = context.l10n;

    final head = _header(context, l);
    final kpi = _kpiRow(context, l);
    final stageCard = _stageCard(context, l, st);
    final contactCard = _infoCard(context, t.leadsContactCard, [
      (
        t.leadsFieldFullName,
        [l['first_name'], l['last_name']]
            .where((e) => (e ?? '').toString().isNotEmpty)
            .join(' ')
      ),
      (t.leadsFieldCompany, l['company_name']),
      (t.leadsFieldPhone, l['phone']),
      (t.leadsFieldPhone2, l['phone2']),
      (t.leadsFieldWhatsapp, l['whatsapp']),
      (t.leadsFieldEmail, l['email']),
    ]);
    final oppCard = _infoCard(context, t.leadsOpportunityCard, [
      (t.leadsFieldSource, l['source']),
      (t.leadsFieldMedium, l['medium']),
      (t.leadsFieldCampaign, l['campaign']),
      (t.leadsFieldExpectedClose, dayText(l['expected_close_date'])),
      if (st == 'lost') (t.leadsFieldLostReason, l['lost_reason']),
    ]);
    final addrCard = _infoCard(context, t.leadsAddressCard, [
      (t.leadsFieldAddress, l['address']),
      (t.leadsFieldCity, l['city']),
      (t.leadsFieldDistrict, l['district']),
    ]);
    final notesCard = (l['notes'] ?? '').toString().isEmpty
        ? null
        : _sectionCard(
            context,
            t.leadsNotesCard,
            Text(l['notes'].toString(),
                style: context.type.bodySm
                    .copyWith(height: 1.5, color: p.onSurface)));
    final locCard = (lat != null && lng != null)
        ? _sectionCard(
            context,
            t.leadsLocationCard,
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
                            style: context.type.label
                                .copyWith(color: p.primaryInk)),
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

    return RefreshIndicator(
      onRefresh: () => context.read<LeadDetailCubit>().load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 116),
        children: [
          Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(children: children)))
        ],
      ),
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
              style: context.type.title.copyWith(color: p.ink2)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.subtitle),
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
                          style: context.type.label.copyWith(
                              color: p.ink3, fontWeight: FontWeight.w400)),
                    ]),
                ]),
          ]),
        ),
      ]),
    );
  }

  // ---- KPI row ---------------------------------------------------------------
  Widget? _kpiRow(BuildContext context, Map<String, dynamic> l) {
    final value = leadValueText(l);
    final hasProb = l['probability'] != null && l['probability'] != 0;
    if (value == null && !hasProb) return null;
    return Row(children: [
      _kpi(context, context.l10n.leadsKpiValue, value ?? '—'),
      const SizedBox(width: 12),
      _kpi(context, context.l10n.leadsKpiProbability,
          '%${l['probability'] ?? 0}'),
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
              style:
                  context.type.caption.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: context.type.headline.copyWith(letterSpacing: -.4)),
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
        _sectionLabel(context, context.l10n.leadsStageCard),
        const SizedBox(height: 11),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in leadStatuses)
            ChoiceChip(
              label: Text(leadStatusLabel(context.l10n, s)),
              selected: st == s,
              showCheckmark: false,
              // Mevcut asama pasif cizilmez (soluk metin okunmuyordu);
              // dokununca bir sey olmaz.
              onSelected: _busy
                  ? null
                  : (_) {
                      if (st != s) _changeStatus(context, s);
                    },
            ),
        ]),
        if (_busy) ...[
          const SizedBox(height: 10),
          const LinearProgressIndicator(minHeight: 2),
        ],
        const SizedBox(height: 12),
        converted.isNotEmpty
            ? HanioButton(context.l10n.leadsOpenPartner,
                icon: Icons.open_in_new,
                tone: HanioTone.neutral,
                expand: true,
                onPressed: () => context.goPartnerDetail(converted))
            : HanioButton(context.l10n.leadsConvert,
                icon: Icons.person_add_alt_1,
                expand: true,
                loading: _busy,
                onPressed: () => _convert(context)),
      ]),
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
    return Text(t.toUpperCase(),
        style: context.type.caption
            .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6));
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
                    style: context.type.bodySm.copyWith(color: p.ink3)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    visible[i].$2.toString(),
                    textAlign: TextAlign.right,
                    style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w700, color: p.onSurface),
                  ),
                ),
              ]),
            ),
        ]));
  }

  Widget _statusChip(BuildContext context, String st) => st.isEmpty
      ? const SizedBox.shrink()
      : leadStatusChip(context.palette, context.l10n, st);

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
