import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../survey/survey_module.dart';
import '../data/visit_repository.dart';
import '../logic/visit_list_cubit.dart';
import '../logic/visit_rules.dart';
import '../visits_module.dart';
import 'visit_labels.dart';
import 'widgets/visit_form_dialog.dart';
import '../../../l10n/l10n.dart';

bool _isOwner(BuildContext context) =>
    context.select((AuthCubit c) => c.state.user?.role) == 'owner';

class VisitsListPage extends StatelessWidget {
  const VisitsListPage({super.key, this.openNew = false});

  /// true ise liste acilinca "Yeni ziyaret" formu da acilir (VisitRoutes.create).
  final bool openNew;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VisitListCubit(VisitRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<VisitListCubit>().load(silent: true),
        child: _OpenNew(
          openNew: openNew,
          child: isWide(context) ? const _WebView() : const _MobileView(),
        ),
      ),
    );
  }
}

/// `?new=1` ile gelindiginde formu bir kez acar ve adresi listeye dondurur
/// (sayfa ayni anahtarla kaldigi icin sonraki istek de calisir).
class _OpenNew extends StatefulWidget {
  const _OpenNew({required this.openNew, required this.child});
  final bool openNew;
  final Widget child;

  @override
  State<_OpenNew> createState() => _OpenNewState();
}

class _OpenNewState extends State<_OpenNew> {
  @override
  void initState() {
    super.initState();
    if (widget.openNew) _schedule();
  }

  @override
  void didUpdateWidget(_OpenNew old) {
    super.didUpdateWidget(old);
    if (widget.openNew && !old.openNew) _schedule();
  }

  void _schedule() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.goVisits();
      _openCreate(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> _openCreate(BuildContext context) async {
  final cubit = context.read<VisitListCubit>();
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const VisitFormDialog(),
  );
  if (ok == true) cubit.load(silent: true);
}

/// Bos liste: filtre aktifse "sonuc yok", degilse "Ziyaret ekle" CTA'si.
Widget _empty(BuildContext context) {
  final cubit = context.read<VisitListCubit>();
  if (cubit.hasFilter) return HanioNoResults(onClear: cubit.clearFilters);
  return HanioEmptyState(
    icon: Icons.location_on_outlined,
    title: context.l10n.visitsEmptyTitle,
    subtitle: context.l10n.visitsEmptySubtitle,
    action: FilledButton.icon(
        onPressed: () => _openCreate(context),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.visitsAddVisit)),
  );
}

/// Musteri adi yuklenemediyse (silinmis vb.) genel etiket.
String _customerName(VisitListState state, Map<String, dynamic> m) =>
    state.names[(m['customer_id'] ?? '').toString()] ?? '';

// Durum çipi: açık = amber, kapalı = teal (palette token'ları).
Widget _statusChip(BuildContext context, bool open) {
  final p = context.palette;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: open ? p.accentBg : p.primaryTint,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      open ? context.l10n.visitsStatusOpen : context.l10n.visitsStatusClosed,
      style: context.type.caption.copyWith(
          fontWeight: FontWeight.w800,
          color: open ? p.accentInk : p.primaryInk),
    ),
  );
}

/// Musteri adi, amac ya da notta sunucu aramasi (yazdikca, 400 ms gecikmeli).
class _Search extends StatefulWidget {
  const _Search();
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final _ctrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400),
        () => mounted ? context.read<VisitListCubit>().search(v) : null);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Filtreler disaridan temizlenince kutu da bosalsin.
    final q = context.select((VisitListCubit c) => c.state.query);
    if (q.isEmpty && _ctrl.text.isNotEmpty && _debounce?.isActive != true) {
      _ctrl.clear();
    }
    return TextField(
      controller: _ctrl,
      textInputAction: TextInputAction.search,
      onChanged: _changed,
      onSubmitted: (v) {
        _debounce?.cancel();
        context.read<VisitListCubit>().search(v);
      },
      decoration: InputDecoration(
        isDense: true,
        hintText: context.l10n.visitsSearchHint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _ctrl.text.isEmpty
            ? null
            : IconButton(
                tooltip: context.l10n.visitsSearchClear,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  _debounce?.cancel();
                  _ctrl.clear();
                  context.read<VisitListCubit>().search('');
                  setState(() {});
                },
              ),
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters();
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = [
      HanioFilter('all', l.visitsFilterAll),
      HanioFilter('open', l.visitsStatusOpen),
      HanioFilter('planned', l.visitsTypePlanned),
      HanioFilter('unplanned', l.visitsTypeUnplanned),
    ];
    final current = context.select((VisitListCubit c) => c.state.filter);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: HanioFilterChips(
        filters: items,
        selected: current,
        onSelect: context.read<VisitListCubit>().setFilter,
      ),
    );
  }
}

// DESKTOP
class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text(context.l10n.visitsListTitle, style: context.type.kpi),
          const SizedBox(width: 6),
          BlocBuilder<VisitListCubit, VisitListState>(
              builder: (_, s) =>
                  Text('· ${s.total}', style: context.type.caption)),
          const Spacer(),
          const SizedBox(width: 280, child: _Search()),
          const SizedBox(width: 8),
          if (_isOwner(context))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                  onPressed: () => context.goSurveyQuestions(),
                  icon: const Icon(Icons.quiz_outlined),
                  label: Text(context.l10n.visitsSurveyQuestions)),
            ),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.visitsAdd)),
        ]),
      ),
      const _Filters(),
      const Expanded(child: _Table()),
      const _Pager(compact: false),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, state) {
        if (state.status == VisitListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == VisitListStatus.error) {
          return HanioError(
              message: state.error,
              onRetry: context.read<VisitListCubit>().load);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: context.type.micro
                    .copyWith(fontWeight: FontWeight.w700, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  head(context.l10n.visitsColCustomerPurpose, 4),
                  head(context.l10n.visitsColType, 2),
                  head(context.l10n.visitsColDate, 3),
                  head(context.l10n.visitsColStatus, 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [_empty(context)])
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: p.line),
                        itemBuilder: (_, i) =>
                            _row(context, state, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(
      BuildContext context, VisitListState state, Map<String, dynamic> m) {
    final p = context.palette;
    final open = visitIsOpen(m);
    final accent = open ? p.accent : p.primary;
    final cust = _customerName(state, m);
    final title = cust.isEmpty
        ? (m['purpose'] ?? context.l10n.visitsDetailTitle).toString()
        : cust;
    return InkWell(
      onTap: () => context.goVisitDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 4,
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                      color: open ? p.accentBg : p.primaryTint,
                      borderRadius: BorderRadius.circular(11)),
                  child:
                      Icon(Icons.location_on_outlined, color: accent, size: 18),
                ),
                const SizedBox(width: 11),
                Flexible(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: p.onSurface)),
                      if (cust.isNotEmpty &&
                          (m['purpose'] ?? '').toString().isNotEmpty)
                        Text(m['purpose'].toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.caption),
                    ])),
              ])),
          Expanded(
              flex: 2,
              child: Text(
                  visitTypeLabel(context.l10n, (m['type'] ?? '').toString()) ??
                      '—',
                  style: context.type.bodySm.copyWith(color: p.ink3))),
          Expanded(
              flex: 3,
              child: Text(visitWhenText(m),
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w400, color: p.ink3))),
          Expanded(
              flex: 2,
              child: Align(
                  alignment: Alignment.centerRight,
                  child: _statusChip(context, open))),
          SizedBox(
              width: 34,
              child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
        ]),
      ),
    );
  }
}

// MOBILE
class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: () => _openCreate(context))],
        child: Column(children: [
          PageActionBar(actions: [
            if (_isOwner(context))
              IconButton(
                  tooltip: context.l10n.visitsSurveyQuestions,
                  icon: const Icon(Icons.quiz_outlined),
                  onPressed: () => context.goSurveyQuestions()),
          ]),
          const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 4), child: _Search()),
          const _Filters(),
          const SizedBox(height: 6),
          const Expanded(child: _Cards()),
        ]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, state) {
        if (state.status == VisitListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final cubit = context.read<VisitListCubit>();
        Widget scroll(List<Widget> children) => RefreshIndicator(
              onRefresh: () => cubit.load(silent: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
                children: children,
              ),
            );
        if (state.status == VisitListStatus.error) {
          return scroll([
            const SizedBox(height: 40),
            HanioError(message: state.error, onRetry: cubit.load),
          ]);
        }
        if (state.items.isEmpty) return scroll([_empty(context)]);
        return RefreshIndicator(
          onRefresh: () => cubit.load(silent: true),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
            itemCount: state.items.length + 1,
            // Son oge: sayfalayici (sabit alt cubuk degil; hub'in altinda kalmaz).
            itemBuilder: (_, i) => i == state.items.length
                ? const _Pager(compact: true)
                : _card(context, state, state.items[i]),
          ),
        );
      },
    );
  }

  Widget _card(
      BuildContext context, VisitListState state, Map<String, dynamic> m) {
    final p = context.palette;
    final open = visitIsOpen(m);
    final cust = _customerName(state, m);
    final title = cust.isEmpty
        ? (m['purpose'] ?? context.l10n.visitsDetailTitle).toString()
        : cust;
    final sub = [
      if (cust.isNotEmpty && (m['purpose'] ?? '').toString().isNotEmpty)
        m['purpose'],
      visitTypeLabel(context.l10n, (m['type'] ?? '').toString()) ?? '',
      visitWhenText(m),
    ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.goVisitDetail('${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.title),
                      const SizedBox(height: 3),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.caption),
                    ]),
              ),
              const SizedBox(width: 12),
              _statusChip(context, open),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Mobilde liste sonunda kart (inline), geniste tablo altinda serit.
class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, s) => HanioPager(
        page: s.page,
        pageSize: s.pageSize,
        total: s.total,
        inline: compact,
        noun: context.l10n.visitsPagerNoun,
        onPage: context.read<VisitListCubit>().setPage,
      ),
    );
  }
}
