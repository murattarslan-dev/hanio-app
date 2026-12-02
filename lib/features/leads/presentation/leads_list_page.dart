import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/lead_repository.dart';
import '../leads_module.dart';
import '../logic/lead_list_cubit.dart';
import '../logic/lead_rules.dart';

class LeadsListPage extends StatelessWidget {
  const LeadsListPage({super.key, this.openNew = false});

  /// true ise liste acilinca "Yeni aday" formu da acilir (LeadRoutes.create).
  final bool openNew;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeadListCubit(LeadRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<LeadListCubit>().load(silent: true),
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
      context.goLeads();
      _openCreate(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> _openCreate(BuildContext context) async {
  final cfg = moduleByKey('leads')!;
  final repo = LeadRepository();
  await openCrudForm(context, config: cfg, onSave: (b) async {
    try {
      await repo.create(b);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  });
  if (context.mounted) context.read<LeadListCubit>().load(silent: true);
}

class _Search extends StatefulWidget {
  const _Search();
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Filtreler disaridan temizlenince kutu da bosalsin.
    final q = context.select((LeadListCubit c) => c.state.query);
    if (q.isEmpty && _ctrl.text.isNotEmpty) _ctrl.clear();
    return TextField(
      controller: _ctrl,
      textInputAction: TextInputAction.search,
      onSubmitted: (q) => context.read<LeadListCubit>().search(q.trim()),
      decoration: InputDecoration(
        isDense: true,
        hintText: context.l10n.leadsSearchHint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: q.isEmpty
            ? null
            : IconButton(
                tooltip: context.l10n.leadsSearchClear,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  _ctrl.clear();
                  context.read<LeadListCubit>().search('');
                },
              ),
      ),
    );
  }
}

/// Bos liste: filtre/arama aktifse "sonuc yok", degilse "Aday ekle" CTA'si.
Widget _empty(BuildContext context) {
  final cubit = context.read<LeadListCubit>();
  if (cubit.hasFilter) return HanioNoResults(onClear: cubit.clearFilters);
  return HanioEmptyState(
    icon: Icons.person_add_alt_1_outlined,
    title: context.l10n.leadsEmptyTitle,
    subtitle: context.l10n.leadsEmptySubtitle,
    action: FilledButton.icon(
        onPressed: () => _openCreate(context),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.leadsAdd)),
  );
}

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.substring(0, 1);
  final second = parts.length > 1 ? parts.last.substring(0, 1) : '';
  return (first + second).toUpperCase();
}

String _leadSub(Map<String, dynamic> m) {
  for (final k in const ['company_name', 'phone', 'source']) {
    final v = (m[k] ?? '').toString();
    if (v.isNotEmpty) return v;
  }
  return '';
}

Widget _avatar(AppPalette p, String name,
        {double size = 44, double radius = 13, bool small = false}) =>
    Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.line2),
      ),
      child: Text(_initials(name),
          style: (small ? HanioType(p).caption : HanioType(p).body)
              .copyWith(fontWeight: FontWeight.w800, color: p.ink2)),
    );

/// Asama rozeti; liste ve detay ayni renkleri kullanir.
Widget leadStatusChip(AppPalette p, AppLocalizations l, String st) {
  final label = st.isEmpty ? '—' : leadStatusLabel(l, st);
  final (bg, fg) = switch (leadStatusTone(st)) {
    LeadTone.positive => (p.primaryTint, p.primaryInk),
    LeadTone.proposal => (p.accentBg, p.accentInk),
    LeadTone.negative => (p.dangerBg, p.danger),
    LeadTone.neutral => (p.surfaceAlt, p.ink2),
  };
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration:
        BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
    child: Text(label,
        style: HanioType(p)
            .caption
            .copyWith(fontWeight: FontWeight.w800, color: fg)),
  );
}

class _Filters extends StatelessWidget {
  const _Filters();
  @override
  Widget build(BuildContext context) {
    final cur = context.select((LeadListCubit c) => c.state.filter);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: HanioFilterChips(
        filters: [
          HanioFilter('', context.l10n.leadsFilterAll),
          for (final s in leadStatuses)
            HanioFilter(s, leadStatusLabel(context.l10n, s)),
        ],
        selected: cur,
        onSelect: context.read<LeadListCubit>().setFilter,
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
          Text(context.l10n.leadsTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<LeadListCubit, LeadListState>(
              builder: (_, s) => Text(context.l10n.leadsTotalCount(s.total),
                  style: context.type.caption)),
          const Spacer(),
          const SizedBox(width: 260, child: _Search()),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.leadsAddShort)),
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
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, state) {
        if (state.status == LeadListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == LeadListStatus.error) {
          return HanioError(
              message: state.error,
              onRetry: context.read<LeadListCubit>().load);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: context.type.micro
                    .copyWith(fontWeight: FontWeight.w800, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line),
                boxShadow: p.shadowSm),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  head(context.l10n.leadsColumnLead, 4),
                  head(context.l10n.leadsColumnStatus, 2),
                  head(context.l10n.leadsColumnSource, 2),
                  head(context.l10n.leadsColumnValue, 2, r: true),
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
                        itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final st = (m['status'] ?? '').toString();
    final name = (m['name'] ?? '').toString();
    return InkWell(
      onTap: () => context.goLeadDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 4,
              child: Row(children: [
                _avatar(p, name, size: 34, radius: 10, small: true),
                const SizedBox(width: 11),
                Flexible(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: p.onSurface)),
                      if ((m['company_name'] ?? '').toString().isNotEmpty)
                        Text(m['company_name'].toString(),
                            style: context.type.caption),
                    ])),
              ])),
          Expanded(
              flex: 2,
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: leadStatusChip(p, context.l10n, st))),
          Expanded(
              flex: 2,
              child: Text((m['source'] ?? '—').toString(),
                  style: context.type.bodySm.copyWith(color: p.ink3))),
          Expanded(
              flex: 2,
              child: Text(leadValueText(m) ?? '—',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: p.onSurface))),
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
        child: const Column(children: [
          Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: _Search()),
          _Filters(),
          Expanded(child: _Cards()),
        ]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, state) {
        if (state.status == LeadListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final cubit = context.read<LeadListCubit>();
        Widget scroll(List<Widget> children) => RefreshIndicator(
              onRefresh: () => cubit.load(silent: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
                children: children,
              ),
            );
        if (state.status == LeadListStatus.error) {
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
            itemCount: state.items.length + 1,
            // Son oge: sayfalayici (sabit alt cubuk degil; hub'in altinda kalmaz).
            itemBuilder: (_, i) => i == state.items.length
                ? const _Pager(compact: true)
                : _card(context, state.items[i]),
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final st = (m['status'] ?? '').toString();
    final name = (m['name'] ?? '').toString();
    final sub = _leadSub(m);
    final value = leadValueText(m);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.goLeadDetail('${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            child: Row(children: [
              _avatar(p, name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.title),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(children: [
                          Icon(Icons.person_outline, size: 13, color: p.ink3),
                          const SizedBox(width: 5),
                          Expanded(
                              child: Text(sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.type.label.copyWith(
                                      color: p.ink3,
                                      fontWeight: FontWeight.w400))),
                        ]),
                      ],
                    ]),
              ),
              const SizedBox(width: 10),
              Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    leadStatusChip(p, context.l10n, st),
                    if (value != null) ...[
                      const SizedBox(height: 6),
                      Text(value,
                          style: context.type.bodySm.copyWith(
                              fontWeight: FontWeight.w800, color: p.onSurface)),
                    ],
                  ]),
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
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, s) => HanioPager(
        page: s.page,
        pageSize: s.pageSize,
        total: s.total,
        inline: compact,
        noun: context.l10n.leadsPagerNoun,
        onPage: context.read<LeadListCubit>().setPage,
      ),
    );
  }
}
