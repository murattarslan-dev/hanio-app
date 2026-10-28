import 'package:flutter/material.dart';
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
import '../visits_module.dart';
import 'widgets/visit_form_dialog.dart';

const _typeLabels = {'planned': 'Planlı', 'unplanned': 'Plansız'};

bool _isOwner(BuildContext context) =>
    context.select((AuthCubit c) => c.state.user?.role) == 'owner';

class VisitsListPage extends StatelessWidget {
  const VisitsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VisitListCubit(VisitRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<VisitListCubit>().load(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cubit = context.read<VisitListCubit>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => VisitFormDialog(names: cubit.state.names),
  );
  if (ok == true) cubit.load();
}

String _fmtDate(Map<String, dynamic> m) {
  final d = (m['check_in_at'] ?? m['planned_at'] ?? '')
      .toString()
      .replaceFirst('T', ' ');
  return d.length >= 16 ? d.substring(0, 16) : d;
}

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
      open ? 'Açık' : 'Kapalı',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: open ? p.accentInk : p.primaryInk,
      ),
    ),
  );
}

class _Filters extends StatelessWidget {
  const _Filters();
  static const _items = [
    ('all', 'Tümü'),
    ('open', 'Açık'),
    ('planned', 'Planlı'),
    ('unplanned', 'Plansız'),
  ];
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = context.select((VisitListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: [
        for (final f in _items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => context.read<VisitListCubit>().setFilter(f.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: current == f.$1 ? p.primary : p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: current == f.$1 ? p.primary : p.line2),
                ),
                child: Text(
                  f.$2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: current == f.$1 ? Colors.white : p.ink2,
                  ),
                ),
              ),
            ),
          ),
      ]),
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
          Text('Ziyaretler',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          const SizedBox(width: 6),
          BlocBuilder<VisitListCubit, VisitListState>(
              builder: (_, s) => Text('· ${s.total}',
                  style: TextStyle(color: p.ink3, fontSize: 12))),
          const Spacer(),
          if (_isOwner(context))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                  onPressed: () => context.goSurveyQuestions(),
                  icon: const Icon(Icons.quiz_outlined),
                  label: const Text('Anket Soruları')),
            ),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Ekle')),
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
          return _errBox(context, state.error);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.ink3,
                    letterSpacing: .4)));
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
                  head('MÜŞTERİ / AMAÇ', 4),
                  head('TİP', 2),
                  head('TARİH', 3),
                  head('DURUM', 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child: Text('Ziyaret yok',
                            style: TextStyle(color: p.ink3)))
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
    final open = (m['check_out_at'] ?? '').toString().isEmpty;
    final accent = open ? p.accent : p.primary;
    final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
    final title = cust.isEmpty ? (m['purpose'] ?? 'Ziyaret').toString() : cust;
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
                            style: TextStyle(fontSize: 11.5, color: p.ink3)),
                    ])),
              ])),
          Expanded(
              flex: 2,
              child: Text(_typeLabels[(m['type'] ?? '').toString()] ?? '—',
                  style: TextStyle(fontSize: 13, color: p.ink3))),
          Expanded(
              flex: 3,
              child: Text(_fmtDate(m),
                  style: TextStyle(fontSize: 12.5, color: p.ink3))),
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
                  tooltip: 'Anket Soruları',
                  icon: const Icon(Icons.quiz_outlined),
                  onPressed: () => context.goSurveyQuestions()),
          ]),
          const SizedBox(height: 4),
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
    final p = context.palette;
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, state) {
        if (state.status == VisitListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == VisitListStatus.error) {
          return _errBox(context, state.error);
        }
        if (state.items.isEmpty) {
          return Center(
              child: Text('Ziyaret yok', style: TextStyle(color: p.ink3)));
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
          itemCount: state.items.length + 1,
          // Son oge: sayfalayici (sabit alt cubuk degil; hub'in altinda kalmaz).
          itemBuilder: (_, i) => i == state.items.length
              ? const _Pager(compact: true)
              : _card(context, state, state.items[i]),
        );
      },
    );
  }

  Widget _card(
      BuildContext context, VisitListState state, Map<String, dynamic> m) {
    final p = context.palette;
    final open = (m['check_out_at'] ?? '').toString().isEmpty;
    final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
    final title = cust.isEmpty ? (m['purpose'] ?? 'Ziyaret').toString() : cust;
    final sub = [
      if (cust.isNotEmpty && (m['purpose'] ?? '').toString().isNotEmpty)
        m['purpose'],
      _typeLabels[(m['type'] ?? '').toString()] ?? '',
      _fmtDate(m),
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
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: p.onSurface)),
                      const SizedBox(height: 3),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.ink3)),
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

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 28),
      const SizedBox(height: 8),
      Text(err ?? 'Hata', style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<VisitListCubit>().load(),
          child: const Text('Tekrar dene')),
    ]),
  );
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
        onPage: context.read<VisitListCubit>().setPage,
      ),
    );
  }
}
