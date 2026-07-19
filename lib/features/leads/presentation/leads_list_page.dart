import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/lead_repository.dart';
import '../logic/lead_list_cubit.dart';

const leadStatusLabels = {
  'new': 'Yeni', 'contacted': 'Görüşüldü', 'qualified': 'Nitelikli',
  'proposal': 'Teklif', 'won': 'Kazanıldı', 'lost': 'Kaybedildi',
};
const leadStatusColors = {
  'new': Color(0xFF2563EB), 'contacted': Color(0xFF0891B2), 'qualified': Color(0xFF7C3AED),
  'proposal': Color(0xFFD97706), 'won': Color(0xFF059669), 'lost': Color(0xFFDC2626),
};

class LeadsListPage extends StatelessWidget {
  const LeadsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeadListCubit(LeadRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
    );
  }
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
  if (context.mounted) context.read<LeadListCubit>().load();
}

Widget _search(BuildContext context) => TextField(
      onSubmitted: (q) => context.read<LeadListCubit>().search(q),
      decoration: const InputDecoration(isDense: true, hintText: 'Ara', prefixIcon: Icon(Icons.search)),
    );

class _Filters extends StatelessWidget {
  const _Filters();
  @override
  Widget build(BuildContext context) {
    final cur = context.select((LeadListCubit c) => c.state.filter);
    final entries = [const MapEntry('', 'Tümü'), ...leadStatusLabels.entries];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final e in entries) Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(label: Text(e.value), selected: cur == e.key, onSelected: (_) => context.read<LeadListCubit>().setFilter(e.key)),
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
          Text('Adaylar', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<LeadListCubit, LeadListState>(builder: (_, s) => Text('· ${s.total} aday', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          SizedBox(width: 240, child: _search(context)),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: () => _openCreate(context), icon: const Icon(Icons.add), label: const Text('Ekle')),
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
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, state) {
        if (state.status == LeadListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == LeadListStatus.error) return _errBox(context, state.error);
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
                child: Row(children: [head('ADAY', 4), head('DURUM', 2), head('KAYNAK', 2), head('TAHMİNİ DEĞER', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Aday yok', style: TextStyle(color: scheme.outline)))
                    : ListView.separated(itemCount: state.items.length, separatorBuilder: (_, __) => Divider(height: 1, color: scheme.outlineVariant), itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final st = (m['status'] ?? '').toString();
    final color = leadStatusColors[st] ?? scheme.outline;
    return InkWell(
      onTap: () => context.go('/m/leads/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 4, child: Row(children: [
            CircleAvatar(radius: 17, backgroundColor: color.withValues(alpha: .15), child: Icon(Icons.person_outline, color: color, size: 18)),
            const SizedBox(width: 11),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((m['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if ((m['company_name'] ?? '').toString().isNotEmpty) Text(m['company_name'].toString(), style: TextStyle(fontSize: 11.5, color: scheme.outline)),
            ])),
          ])),
          Expanded(flex: 2, child: _tag(leadStatusLabels[st] ?? st, color)),
          Expanded(flex: 2, child: Text((m['source'] ?? '—').toString(), style: TextStyle(fontSize: 13, color: scheme.outline))),
          Expanded(flex: 2, child: Text(money(m['estimated_value'], currency: (m['currency'] ?? '').toString()), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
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
      appBar: AppBar(title: const Text('Adaylar'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home'))),
      floatingActionButton: FloatingActionButton(onPressed: () => _openCreate(context), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(compact: true),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 2), child: _search(context)),
        const _Filters(),
        const Expanded(child: _Cards()),
      ]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, state) {
        if (state.status == LeadListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == LeadListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Aday yok', style: TextStyle(color: scheme.outline)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          itemCount: state.items.length,
          itemBuilder: (_, i) => _card(context, state.items[i]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final st = (m['status'] ?? '').toString();
    final color = leadStatusColors[st] ?? scheme.outline;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/leads/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Column(children: [
              Row(children: [
                CircleAvatar(radius: 22, backgroundColor: color.withValues(alpha: .15), child: Icon(Icons.person_outline, color: color, size: 22)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((m['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text([
                    if ((m['company_name'] ?? '').toString().isNotEmpty) m['company_name'],
                    if ((m['phone'] ?? '').toString().isNotEmpty) m['phone'],
                  ].join('  ·  '), style: TextStyle(fontSize: 12, color: scheme.outline)),
                ])),
                _tag(leadStatusLabels[st] ?? st, color),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                if ((m['source'] ?? '').toString().isNotEmpty) Text(m['source'].toString(), style: TextStyle(fontSize: 12, color: scheme.outline)),
                const Spacer(),
                Text(money(m['estimated_value'], currency: (m['currency'] ?? '').toString()), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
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
        FilledButton(onPressed: () => context.read<LeadListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<LeadListCubit>();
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
