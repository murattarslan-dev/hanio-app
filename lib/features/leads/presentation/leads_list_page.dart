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
  'new': 'Yeni',
  'contacted': 'Gorusuldu',
  'qualified': 'Nitelikli',
  'proposal': 'Teklif',
  'won': 'Kazanildi',
  'lost': 'Kaybedildi',
};

const leadStatusColors = {
  'new': Color(0xFF2563EB),
  'contacted': Color(0xFF0891B2),
  'qualified': Color(0xFF7C3AED),
  'proposal': Color(0xFFD97706),
  'won': Color(0xFF059669),
  'lost': Color(0xFFDC2626),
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
  await openCrudForm(
    context,
    config: cfg,
    onSave: (b) async {
      try {
        await repo.create(b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    },
  );
  if (context.mounted) context.read<LeadListCubit>().load();
}

Widget _searchField(BuildContext context) => TextField(
      onSubmitted: (q) => context.read<LeadListCubit>().search(q),
      decoration: const InputDecoration(
          isDense: true, hintText: 'Ara', prefixIcon: Icon(Icons.search)),
    );

class _Filters extends StatelessWidget {
  const _Filters();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LeadListCubit>();
    final current = context.select((LeadListCubit c) => c.state.filter);
    final entries = [const MapEntry('', 'Tumu'), ...leadStatusLabels.entries];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final e = entries[i];
          return ChoiceChip(
            label: Text(e.value),
            selected: current == e.key,
            onSelected: (_) => cubit.setFilter(e.key),
          );
        },
      ),
    );
  }
}

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Adaylar'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), child: _searchField(context)),
        const _Filters(),
        const SizedBox(height: 4),
        const Expanded(child: _List()),
      ]),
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
          Text('Adaylar', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          SizedBox(width: 260, child: _searchField(context)),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => _openCreate(context),
            icon: const Icon(Icons.add),
            label: const Text('Ekle'),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      const _Filters(),
      const SizedBox(height: 4),
      const Expanded(child: _List()),
    ]);
  }
}

class _List extends StatelessWidget {
  const _List();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeadListCubit, LeadListState>(
      builder: (context, state) {
        switch (state.status) {
          case LeadListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case LeadListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<LeadListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case LeadListStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                  child: Text('Aday yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<LeadListCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = state.items[i];
                  final st = (m['status'] ?? '').toString();
                  final color = leadStatusColors[st] ?? Theme.of(context).colorScheme.outline;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.15),
                      child: Icon(Icons.person_outline, color: color, size: 20),
                    ),
                    title: Text((m['name'] ?? '').toString()),
                    subtitle: Text([
                      if ((m['company_name'] ?? '').toString().isNotEmpty) m['company_name'],
                      if ((m['phone'] ?? '').toString().isNotEmpty) m['phone'],
                      money(m['estimated_value'], currency: (m['currency'] ?? '').toString()),
                    ].join('  ·  ')),
                    trailing: Chip(
                      label: Text(leadStatusLabels[st] ?? st,
                          style: TextStyle(color: color, fontSize: 12)),
                      backgroundColor: color.withValues(alpha: 0.12),
                      side: BorderSide.none,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onTap: () => context.go('/m/leads/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
