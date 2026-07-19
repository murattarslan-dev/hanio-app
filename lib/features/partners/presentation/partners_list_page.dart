import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/partner_repository.dart';
import '../logic/partner_list_cubit.dart';

class PartnersListPage extends StatelessWidget {
  const PartnersListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PartnerListCubit(PartnerRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cfg = moduleByKey('customers')!;
  final repo = PartnerRepository();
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
  if (context.mounted) context.read<PartnerListCubit>().load();
}

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Partnerler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          ImportExportMenu(
            basePath: '/customers',
            fileBase: 'partnerler',
            onImported: () => context.read<PartnerListCubit>().load(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: const Column(children: [_FilterBar(), Expanded(child: _List())]),
    );
  }
}

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Text('Partnerler', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              ImportExportMenu(
                basePath: '/customers',
                fileBase: 'partnerler',
                onImported: () => context.read<PartnerListCubit>().load(),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => _openCreate(context),
                icon: const Icon(Icons.add),
                label: const Text('Ekle'),
              ),
            ],
          ),
        ),
        const _FilterBar(),
        const Expanded(child: _List()),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  static const _filters = [('all', 'Tumu'), ('customer', 'Musteri'), ('supplier', 'Tedarikci')];
  @override
  Widget build(BuildContext context) {
    final current = context.select((PartnerListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final f in _filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(f.$2),
                selected: current == f.$1,
                onSelected: (_) => context.read<PartnerListCubit>().setFilter(f.$1),
              ),
            ),
        ],
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        switch (state.status) {
          case PartnerListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case PartnerListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<PartnerListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case PartnerListStatus.loaded:
            final items = state.filtered;
            if (items.isEmpty) {
              return Center(
                  child: Text('Kayit yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<PartnerListCubit>().load(),
              child: ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = items[i];
                  final roles = [
                    if (m['is_customer'] == true) 'Musteri',
                    if (m['is_supplier'] == true) 'Tedarikci',
                  ].join('/');
                  return ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.handshake_outlined, size: 20)),
                    title: Text((m['name'] ?? '').toString()),
                    subtitle: Text(
                        '${roles.isEmpty ? '' : '$roles  ·  '}Bakiye: ${money(m['current_balance'])}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/m/customers/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
