import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/visit_repository.dart';
import '../logic/visit_list_cubit.dart';
import 'widgets/visit_form_dialog.dart';

bool _isOwner(BuildContext context) =>
    context.select((AuthCubit c) => c.state.user?.role) == 'owner';

const _typeLabels = {'planned': 'Planli', 'unplanned': 'Plansiz'};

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

class _Filters extends StatelessWidget {
  const _Filters();
  static const _items = [
    ('all', 'Tumu'),
    ('open', 'Acik'),
    ('planned', 'Planli'),
    ('unplanned', 'Plansiz'),
  ];
  @override
  Widget build(BuildContext context) {
    final current = context.select((VisitListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final f in _items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f.$2),
              selected: current == f.$1,
              onSelected: (_) => context.read<VisitListCubit>().setFilter(f.$1),
            ),
          ),
      ]),
    );
  }
}

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ziyaretler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          if (_isOwner(context))
            IconButton(
              tooltip: 'Anket Sorulari',
              icon: const Icon(Icons.quiz_outlined),
              onPressed: () => context.go('/survey-questions'),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: const Column(children: [_Filters(), Expanded(child: _List())]),
    );
  }
}

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(children: [
          Text('Ziyaretler', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          if (_isOwner(context))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                onPressed: () => context.go('/survey-questions'),
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('Anket Sorulari'),
              ),
            ),
          FilledButton.icon(
            onPressed: () => _openCreate(context),
            icon: const Icon(Icons.add),
            label: const Text('Ekle'),
          ),
        ]),
      ),
      const _Filters(),
      const Expanded(child: _List()),
    ]);
  }
}

class _List extends StatelessWidget {
  const _List();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VisitListCubit, VisitListState>(
      builder: (context, state) {
        switch (state.status) {
          case VisitListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case VisitListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<VisitListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case VisitListStatus.loaded:
            final items = state.filtered;
            if (items.isEmpty) {
              return Center(
                  child: Text('Ziyaret yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<VisitListCubit>().load(),
              child: ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = items[i];
                  final open = (m['check_out_at'] ?? '').toString().isEmpty;
                  final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
                  final date = (m['check_in_at'] ?? m['planned_at'] ?? '')
                      .toString()
                      .replaceFirst('T', ' ');
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (open ? const Color(0xFFEA580C) : const Color(0xFF059669))
                          .withValues(alpha: 0.15),
                      child: Icon(Icons.location_on_outlined,
                          color: open ? const Color(0xFFEA580C) : const Color(0xFF059669), size: 20),
                    ),
                    title: Text(cust.isEmpty
                        ? ((m['purpose'] ?? 'Ziyaret').toString())
                        : cust),
                    subtitle: Text([
                      if ((m['purpose'] ?? '').toString().isNotEmpty) m['purpose'],
                      _typeLabels[(m['type'] ?? '').toString()] ?? '',
                      if (date.isNotEmpty) date.length >= 16 ? date.substring(0, 16) : date,
                    ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  ')),
                    trailing: Chip(
                      label: Text(open ? 'Acik' : 'Kapali',
                          style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                      side: BorderSide.none,
                      backgroundColor: (open ? const Color(0xFFEA580C) : const Color(0xFF059669))
                          .withValues(alpha: 0.12),
                    ),
                    onTap: () => context.go('/m/visits/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
