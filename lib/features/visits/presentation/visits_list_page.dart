import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/visit_repository.dart';
import '../logic/visit_list_cubit.dart';
import 'widgets/visit_form_dialog.dart';

const _open = Color(0xFFEA580C);
const _closed = Color(0xFF059669);
const _typeLabels = {'planned': 'Planlı', 'unplanned': 'Plansız'};

bool _isOwner(BuildContext context) =>
    context.select((AuthCubit c) => c.state.user?.role) == 'owner';

class VisitsListPage extends StatelessWidget {
  const VisitsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VisitListCubit(VisitRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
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
  final d = (m['check_in_at'] ?? m['planned_at'] ?? '').toString().replaceFirst('T', ' ');
  return d.length >= 16 ? d.substring(0, 16) : d;
}

class _Filters extends StatelessWidget {
  const _Filters();
  static const _items = [
    ('all', 'Tümü'), ('open', 'Açık'), ('planned', 'Planlı'), ('unplanned', 'Plansız'),
  ];
  @override
  Widget build(BuildContext context) {
    final current = context.select((VisitListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final f in _items) Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(label: Text(f.$2), selected: current == f.$1, onSelected: (_) => context.read<VisitListCubit>().setFilter(f.$1)),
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
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          Text('Ziyaretler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<VisitListCubit, VisitListState>(builder: (_, s) => Text('· ${s.total}', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          if (_isOwner(context)) Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(onPressed: () => context.go('/survey-questions'), icon: const Icon(Icons.quiz_outlined), label: const Text('Anket Soruları')),
          ),
          FilledButton.icon(onPressed: () => _openCreate(context), icon: const Icon(Icons.add), label: const Text('Ekle')),
        ]),
      ),
      const _Filters(),
      const Expanded(child: _Table()),
      const _Pager(),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, state) {
        if (state.status == VisitListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == VisitListStatus.error) return _errBox(context, state.error);
        Widget head(String t, int flex, {bool r = false}) => Expanded(flex: flex, child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.outline, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('MÜŞTERİ / AMAÇ', 4), head('TİP', 2), head('TARİH', 3), head('DURUM', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Ziyaret yok', style: TextStyle(color: scheme.outline)))
                    : ListView.separated(itemCount: state.items.length, separatorBuilder: (_, __) => Divider(height: 1, color: scheme.outlineVariant), itemBuilder: (_, i) => _row(context, state, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, VisitListState state, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final open = (m['check_out_at'] ?? '').toString().isEmpty;
    final color = open ? _open : _closed;
    final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
    final title = cust.isEmpty ? (m['purpose'] ?? 'Ziyaret').toString() : cust;
    return InkWell(
      onTap: () => context.go('/m/visits/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 4, child: Row(children: [
            CircleAvatar(radius: 17, backgroundColor: color.withValues(alpha: .15), child: Icon(Icons.location_on_outlined, color: color, size: 18)),
            const SizedBox(width: 11),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (cust.isNotEmpty && (m['purpose'] ?? '').toString().isNotEmpty) Text(m['purpose'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: scheme.outline)),
            ])),
          ])),
          Expanded(flex: 2, child: Text(_typeLabels[(m['type'] ?? '').toString()] ?? '—', style: TextStyle(fontSize: 13, color: scheme.outline))),
          Expanded(flex: 3, child: Text(_fmtDate(m), style: TextStyle(fontSize: 12.5, color: scheme.outline))),
          Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: _tag(open ? 'Açık' : 'Kapalı', color))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: scheme.outline)),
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
      appBar: AppBar(
        title: const Text('Ziyaretler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          if (_isOwner(context)) IconButton(tooltip: 'Anket Soruları', icon: const Icon(Icons.quiz_outlined), onPressed: () => context.go('/survey-questions')),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _openCreate(context), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(),
      body: const Column(children: [_Filters(), Expanded(child: _Cards())]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, state) {
        if (state.status == VisitListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == VisitListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Ziyaret yok', style: TextStyle(color: scheme.outline)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          itemCount: state.items.length,
          itemBuilder: (_, i) => _card(context, state, state.items[i]),
        );
      },
    );
  }

  Widget _card(BuildContext context, VisitListState state, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final open = (m['check_out_at'] ?? '').toString().isEmpty;
    final color = open ? _open : _closed;
    final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
    final title = cust.isEmpty ? (m['purpose'] ?? 'Ziyaret').toString() : cust;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/visits/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Row(children: [
              CircleAvatar(radius: 22, backgroundColor: color.withValues(alpha: .15), child: Icon(Icons.location_on_outlined, color: color, size: 22)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text([
                  if (cust.isNotEmpty && (m['purpose'] ?? '').toString().isNotEmpty) m['purpose'],
                  _typeLabels[(m['type'] ?? '').toString()] ?? '',
                  _fmtDate(m),
                ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  '), style: TextStyle(fontSize: 12, color: scheme.outline)),
              ])),
              const SizedBox(width: 8),
              _tag(open ? 'Açık' : 'Kapalı', color),
            ]),
          ),
        ),
      ),
    );
  }
}

Widget _tag(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
    );

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<VisitListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<VisitListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(visualDensity: VisualDensity.compact, onPressed: on ? cb : null, icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Text('$from–$to / ${s.total}', style: TextStyle(fontSize: 12, color: scheme.outline)),
                const Spacer(),
                nav(Icons.chevron_left, s.page > 1, () => cubit.setPage(s.page - 1)),
                Text('${s.page} / ${s.totalPages}', style: const TextStyle(fontWeight: FontWeight.w600)),
                nav(Icons.chevron_right, s.page < s.totalPages, () => cubit.setPage(s.page + 1)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
