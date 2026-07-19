import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../data/partner_repository.dart';
import '../logic/partner_list_cubit.dart';

const _avatarColors = [
  Color(0xFF0F6E56), Color(0xFF2563EB), Color(0xFFD97706),
  Color(0xFF7C3AED), Color(0xFF0891B2), Color(0xFFDB2777),
];
Color _avatarColor(String s) => _avatarColors[s.hashCode.abs() % _avatarColors.length];
String _initials(String s) {
  final t = s.trim();
  if (t.isEmpty) return '?';
  return t.split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
}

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

const _roles = [('all', 'Tümü'), ('customer', 'Müşteri'), ('supplier', 'Tedarikçi')];

class _FilterChips extends StatelessWidget {
  const _FilterChips();
  @override
  Widget build(BuildContext context) {
    final cur = context.select((PartnerListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final r in _roles)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(r.$2),
              selected: cur == r.$1,
              onSelected: (_) => context.read<PartnerListCubit>().setFilter(r.$1),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------- DESKTOP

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
          Text('Partnerler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<PartnerListCubit, PartnerListState>(
            builder: (_, s) => Text('· ${s.total} kayıt', style: TextStyle(color: scheme.outline, fontSize: 12)),
          ),
          const Spacer(),
          SizedBox(width: 240, child: _search(context)),
          const SizedBox(width: 8),
          ImportExportMenu(basePath: '/customers', fileBase: 'partnerler', onImported: () => context.read<PartnerListCubit>().load()),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: () => context.go('/m/customers/new'), icon: const Icon(Icons.add), label: const Text('Ekle')),
        ]),
      ),
      const _FilterChips(),
      const Expanded(child: _Table()),
      const _Pager(compact: false),
    ]);
  }
}

Widget _search(BuildContext context) => TextField(
      onSubmitted: (q) => context.read<PartnerListCubit>().search(q),
      decoration: const InputDecoration(isDense: true, hintText: 'Ara', prefixIcon: Icon(Icons.search)),
    );

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        if (state.status == PartnerListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == PartnerListStatus.error) {
          return _errBox(context, state.error);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
              flex: flex,
              child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.outline, letterSpacing: .4)),
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('PARTNER', 3), head('ROLLER', 2), head('İLETİŞİM', 3), head('ŞEHİR', 2), head('BAKİYE', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Kayıt yok', style: TextStyle(color: scheme.outline)))
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: scheme.outlineVariant),
                        itemBuilder: (_, i) => _row(context, state.items[i]),
                      ),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final name = (m['name'] ?? '').toString();
    final bal = money(m['current_balance']);
    final hasBal = (m['current_balance'] is num) && (m['current_balance'] as num) != 0;
    return InkWell(
      onTap: () => context.go('/m/customers/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 3, child: Row(children: [
            _avatar(name, 34, 10),
            const SizedBox(width: 11),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text((m['type'] ?? '').toString(), style: TextStyle(fontSize: 11.5, color: scheme.outline)),
            ])),
          ])),
          Expanded(flex: 2, child: Wrap(spacing: 5, runSpacing: 4, children: _roleTags(m))),
          Expanded(flex: 3, child: Text([
            if ((m['phone'] ?? '').toString().isNotEmpty) m['phone'],
            if ((m['email'] ?? '').toString().isNotEmpty) m['email'],
          ].join('\n'), style: TextStyle(fontSize: 12, color: scheme.outline))),
          Expanded(flex: 2, child: Text((m['city'] ?? '—').toString())),
          Expanded(flex: 2, child: Text(bal, textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, color: hasBal ? const Color(0xFFDC2626) : scheme.outline))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: scheme.outline)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- MOBILE

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Partnerler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          ImportExportMenu(basePath: '/customers', fileBase: 'partnerler', onImported: () => context.read<PartnerListCubit>().load()),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => context.go('/m/customers/new'), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(compact: true),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 2), child: _search(context)),
        const _FilterChips(),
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
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        if (state.status == PartnerListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == PartnerListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Kayıt yok', style: TextStyle(color: scheme.outline)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96), // FAB icin alt bosluk
          itemCount: state.items.length,
          itemBuilder: (_, i) => _card(context, state.items[i]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final name = (m['name'] ?? '').toString();
    final hasBal = (m['current_balance'] is num) && (m['current_balance'] as num) != 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/customers/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Column(children: [
              Row(children: [
                _avatar(name, 44, 12),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text((m['type'] ?? '').toString(), style: TextStyle(fontSize: 12, color: scheme.outline)),
                ])),
                Wrap(spacing: 4, direction: Axis.vertical, crossAxisAlignment: WrapCrossAlignment.end, children: _roleTags(m)),
              ]),
              const SizedBox(height: 12),
              Divider(height: 1, color: scheme.outlineVariant),
              const SizedBox(height: 10),
              Row(children: [
                Icon(Icons.location_on_outlined, size: 15, color: scheme.outline),
                const SizedBox(width: 5),
                Text((m['city'] ?? '—').toString(), style: TextStyle(fontSize: 12.5, color: scheme.outline)),
                const Spacer(),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(money(m['current_balance']), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: hasBal ? const Color(0xFFDC2626) : scheme.outline)),
                  Text('Bakiye', style: TextStyle(fontSize: 11, color: scheme.outline)),
                ]),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- SHARED

Widget _avatar(String name, double size, double radius) => Container(
      width: size, height: size,
      decoration: BoxDecoration(color: _avatarColor(name), borderRadius: BorderRadius.circular(radius)),
      alignment: Alignment.center,
      child: Text(_initials(name), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * .34)),
    );

List<Widget> _roleTags(Map<String, dynamic> m) => [
      if (m['is_customer'] == true) _tag('Müşteri', const Color(0xFF059669)),
      if (m['is_supplier'] == true) _tag('Tedarikçi', const Color(0xFF2563EB)),
    ];

Widget _tag(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
    );

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<PartnerListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<PartnerListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget navBtn(IconData ic, bool on, VoidCallback cb) => IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: on ? cb : null,
              icon: Icon(ic, size: 20),
            );
        return Container(
          decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Text(compact ? '$from–$to / ${s.total}' : '$from–$to / ${s.total} kayıt',
                    style: TextStyle(fontSize: 12, color: scheme.outline)),
                const Spacer(),
                navBtn(Icons.chevron_left, s.page > 1, () => cubit.setPage(s.page - 1)),
                Text('${s.page} / ${s.totalPages}', style: const TextStyle(fontWeight: FontWeight.w600)),
                navBtn(Icons.chevron_right, s.page < s.totalPages, () => cubit.setPage(s.page + 1)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
