import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../data/partner_repository.dart';
import '../logic/partner_list_cubit.dart';
import '../partners_module.dart';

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

List<Widget> _roleTags(Map<String, dynamic> m) => [
      if (m['is_customer'] == true) const HanioChip('Müşteri', tone: HanioTone.teal),
      if (m['is_supplier'] == true) const HanioChip('Tedarikçi', tone: HanioTone.amber),
    ];

// =========================================================== MOBILE

class _MobileView extends StatelessWidget {
  const _MobileView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        final cubit = context.read<PartnerListCubit>();
        final children = <Widget>[
          Row(children: [
            Text('${state.total} kayıt', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.ink3)),
            const Spacer(),
            ImportExportMenu(basePath: '/customers', fileBase: 'partnerler', onImported: cubit.load),
            const SizedBox(width: 8),
            HanioButton('Yeni', icon: Icons.add, onPressed: () => context.goNewPartner()),
          ]),
          _SearchField(onSubmit: cubit.search),
          HanioFilterChips(
            filters: [for (final r in _roles) HanioFilter(r.$1, r.$2)],
            selected: state.filter,
            onSelect: cubit.setFilter,
          ),
        ];

        if (state.status == PartnerListStatus.loading && state.items.isEmpty) {
          children.add(const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator())));
        } else if (state.status == PartnerListStatus.error) {
          children.add(Padding(padding: const EdgeInsets.only(top: 40), child: HanioError(message: state.error, onRetry: cubit.load)));
        } else if (state.items.isEmpty) {
          children.add(Padding(
            padding: const EdgeInsets.only(top: 24),
            child: HanioEmptyState(
              icon: Icons.people_outline,
              title: 'Kayıt yok',
              subtitle: 'İlk partneri ekleyerek başla.',
              action: HanioButton('Yeni partner', icon: Icons.add, onPressed: () => context.goNewPartner()),
            ),
          ));
        } else {
          for (final m in state.items) {
            children.add(_partnerCard(context, m));
          }
          if (state.total > state.pageSize) children.add(_Pager());
        }

        return HanioBody(children: children);
      },
    );
  }

  Widget _partnerCard(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final name = (m['name'] ?? '').toString();
    final contact = (m['type'] ?? '').toString();
    final bal = (m['current_balance'] is num) ? (m['current_balance'] as num).toDouble() : 0.0;
    final hasBal = bal != 0;
    return HanioListCard(
      onTap: () => context.goPartnerDetail('${m['id']}'),
      leading: HanioAvatar(name),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: contact.isEmpty
          ? null
          : Row(children: [
              Icon(Icons.person_outline, size: 13, color: p.ink3),
              const SizedBox(width: 5),
              Flexible(child: Text(contact, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
      footer: Row(children: [
        Expanded(
          child: Row(children: [
            Text(money(bal),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: hasBal ? p.danger : p.ink2)),
            const SizedBox(width: 6),
            Text('Bakiye', style: TextStyle(fontSize: 11.5, color: p.ink3)),
          ]),
        ),
        Wrap(spacing: 6, children: _roleTags(m)),
      ]),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onSubmit});
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onSubmitted: onSubmit,
      decoration: const InputDecoration(isDense: true, hintText: 'Partner ara', prefixIcon: Icon(Icons.search)),
    );
  }
}

class _Pager extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<PartnerListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('$from–$to / ${s.total}', style: TextStyle(fontSize: 12.5, color: p.ink3)),
          const SizedBox(width: 8),
          IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: s.page > 1 ? () => cubit.setPage(s.page - 1) : null,
              icon: const Icon(Icons.chevron_left, size: 20)),
          Text('${s.page} / ${s.totalPages}', style: TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
          IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: s.page < s.totalPages ? () => cubit.setPage(s.page + 1) : null,
              icon: const Icon(Icons.chevron_right, size: 20)),
        ]);
      },
    );
  }
}

// =========================================================== DESKTOP (web)

class _WebView extends StatelessWidget {
  const _WebView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text('Partnerler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<PartnerListCubit, PartnerListState>(
            builder: (_, s) => Text('· ${s.total} kayıt', style: TextStyle(color: p.ink3, fontSize: 12)),
          ),
          const Spacer(),
          SizedBox(width: 240, child: _search(context)),
          const SizedBox(width: 8),
          ImportExportMenu(basePath: '/customers', fileBase: 'partnerler', onImported: () => context.read<PartnerListCubit>().load()),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: () => context.goNewPartner(), icon: const Icon(Icons.add), label: const Text('Ekle')),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: BlocBuilder<PartnerListCubit, PartnerListState>(
            builder: (context, state) => HanioFilterChips(
              filters: [for (final r in _roles) HanioFilter(r.$1, r.$2)],
              selected: state.filter,
              onSelect: context.read<PartnerListCubit>().setFilter,
            ),
          ),
        ),
      ),
      const Expanded(child: _Table()),
      const _WebPager(),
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
    final p = context.palette;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        if (state.status == PartnerListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == PartnerListStatus.error) {
          return HanioError(message: state.error, onRetry: () => context.read<PartnerListCubit>().load());
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
              flex: flex,
              child: Text(t,
                  textAlign: r ? TextAlign.right : TextAlign.left,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.ink3, letterSpacing: .4)),
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
          child: Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(HanioScale.boxRadius),
              border: Border.all(color: p.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('PARTNER', 3), head('ROLLER', 2), head('İLETİŞİM', 3), head('ŞEHİR', 2), head('BAKİYE', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Kayıt yok', style: TextStyle(color: p.ink3)))
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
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
    final p = context.palette;
    final name = (m['name'] ?? '').toString();
    final bal = money(m['current_balance']);
    final hasBal = (m['current_balance'] is num) && (m['current_balance'] as num) != 0;
    return InkWell(
      onTap: () => context.goPartnerDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 3, child: Row(children: [
            HanioAvatar(name, size: 34),
            const SizedBox(width: 11),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text((m['type'] ?? '').toString(), style: TextStyle(fontSize: 11.5, color: p.ink3)),
            ])),
          ])),
          Expanded(flex: 2, child: Wrap(spacing: 5, runSpacing: 4, children: _roleTags(m))),
          Expanded(flex: 3, child: Text([
            if ((m['phone'] ?? '').toString().isNotEmpty) m['phone'],
            if ((m['email'] ?? '').toString().isNotEmpty) m['email'],
          ].join('\n'), style: TextStyle(fontSize: 12, color: p.ink3))),
          Expanded(flex: 2, child: Text((m['city'] ?? '—').toString(), style: TextStyle(color: p.ink2))),
          Expanded(flex: 2, child: Text(bal, textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w800, color: hasBal ? p.danger : p.ink3))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
        ]),
      ),
    );
  }
}

class _WebPager extends StatelessWidget {
  const _WebPager();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<PartnerListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        return Container(
          decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.line))),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(children: [
            Text('$from–$to / ${s.total} kayıt', style: TextStyle(fontSize: 12, color: p.ink3)),
            const Spacer(),
            IconButton(onPressed: s.page > 1 ? () => cubit.setPage(s.page - 1) : null, icon: const Icon(Icons.chevron_left, size: 20)),
            Text('${s.page} / ${s.totalPages}', style: const TextStyle(fontWeight: FontWeight.w700)),
            IconButton(onPressed: s.page < s.totalPages ? () => cubit.setPage(s.page + 1) : null, icon: const Icon(Icons.chevron_right, size: 20)),
          ]),
        );
      },
    );
  }
}
