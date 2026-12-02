import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../data/partner_repository.dart';
import '../logic/partner_list_cubit.dart';
import '../partners_module.dart';
import 'widgets/partner_visuals.dart';
import '../../../l10n/l10n.dart';

/// Partner listesi — tasarim prototipindeki "Partnerler" ekrani.
/// Mobil: yigin kartlar. Web: ayni kartlarin genis (tek satir) varyanti.
class PartnersListPage extends StatelessWidget {
  const PartnersListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PartnerListCubit(PartnerRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<PartnerListCubit>().load(silent: true),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

/// Prototipteki filtre cipleri: Tümü / Müşteri / Tedarikçi / Borçlu.
/// "Borçlu" = vadesi gecmis, odenmemis satis taksiti olan partnerler
/// (API `overdue=true`); rozet tutari `overdue_amount`tan gelir.
List<(String, String)> _filters(AppLocalizations l) => [
      ('all', l.partnersFilterAll),
      ('customer', l.partnersFilterCustomer),
      ('supplier', l.partnersFilterSupplier),
      ('debtor', l.partnersFilterDebtor),
    ];

List<HanioFilter> _filterChips(BuildContext context, PartnerListState s) => [
      for (final f in _filters(context.l10n))
        HanioFilter(f.$1, f.$2, count: s.counts.of(f.$1))
    ];

/// Kart altindaki "yetkili" satiri: Ad Soyad, yoksa telefon.
String _contactLine(Map<String, dynamic> m) {
  final person = [m['first_name'], m['last_name']]
      .where((e) => (e ?? '').toString().trim().isNotEmpty)
      .join(' ')
      .trim();
  if (person.isNotEmpty) return person;
  return (m['phone'] ?? '').toString();
}

// =========================================================== MOBILE

class _MobileView extends StatelessWidget {
  const _MobileView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        final cubit = context.read<PartnerListCubit>();
        final filtered = state.q.isNotEmpty || state.filter != 'all';
        final children = <Widget>[
          Row(children: [
            Text(context.l10n.partnersListCount(state.total),
                style: context.type.body
                    .copyWith(fontWeight: FontWeight.w600, color: p.ink3)),
            const Spacer(),
            ImportExportMenu(
                basePath: '/customers',
                fileBase: 'partnerler',
                onImported: cubit.load),
            const SizedBox(width: 4),
            HanioButton(context.l10n.partnersNewShort,
                icon: Icons.add, onPressed: () => context.goNewPartner()),
          ]),
          _SearchField(
              key: ValueKey('partner-q-${state.q}'),
              initial: state.q,
              onSubmit: cubit.search),
          HanioFilterChips(
            filters: _filterChips(context, state),
            selected: state.filter,
            onSelect: cubit.setFilter,
          ),
        ];

        if (state.status == PartnerListStatus.loading && state.items.isEmpty) {
          children.add(const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: CircularProgressIndicator())));
        } else if (state.status == PartnerListStatus.error) {
          children.add(Padding(
              padding: const EdgeInsets.only(top: 40),
              child: HanioError(message: state.error, onRetry: cubit.load)));
        } else if (state.items.isEmpty) {
          children.add(Padding(
            padding: const EdgeInsets.only(top: 24),
            child: filtered
                ? HanioNoResults(onClear: cubit.clearFilters)
                : HanioEmptyState(
                    icon: Icons.people_outline,
                    title: context.l10n.partnersEmptyTitle,
                    subtitle: context.l10n.partnersEmptySubtitle,
                    action: HanioButton(context.l10n.partnersNewButton,
                        icon: Icons.add,
                        onPressed: () => context.goNewPartner()),
                  ),
          ));
        } else {
          for (final m in state.items) {
            children.add(_MobilePartnerCard(
                partner: m, overdue: PartnerListState.overdueAmount(m)));
          }
          if (state.total > state.pageSize) children.add(const _Pager());
        }

        // Aşağı çekip yenileme: HanioBody (controller'siz ListView) her
        // zaman kaydirilabilir, bos/hata durumunda da calisir.
        return RefreshIndicator(
          onRefresh: () => cubit.load(silent: true),
          child: HanioBody(gap: 10, children: children),
        );
      },
    );
  }
}

/// Prototip mobil kart: ust satir (avatar + ad + yetkili), ayrac,
/// alt satir (net bakiye + Borçlu rozeti + rol cipi).
class _MobilePartnerCard extends StatelessWidget {
  const _MobilePartnerCard({required this.partner, required this.overdue});
  final Map<String, dynamic> partner;

  /// Vadesi gecmis toplam (TRY); 0 ise rozet yok.
  final double overdue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (partner['name'] ?? '').toString();
    final contact = _contactLine(partner);
    final net = PartnerNet.of(partner);
    return HanioListCard(
      onTap: () => context.goPartnerDetail('${partner['id']}'),
      leading: HanioAvatar(name),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: contact.isEmpty
          ? null
          : Row(children: [
              Icon(Icons.person_outline, size: 13, color: p.ink3),
              const SizedBox(width: 5),
              Flexible(
                  child: Text(contact,
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
      footer: Row(children: [
        Expanded(
          child: Text(net.labeledText(context.l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.title.copyWith(color: net.color(p))),
        ),
        const SizedBox(width: 8),
        Wrap(spacing: 6, children: [
          if (overdue > 0) PartnerDebtorChip(amount: overdue),
          ...partnerRoleChips(context.l10n, partner),
        ]),
      ]),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({super.key, required this.onSubmit, this.initial = ''});
  final ValueChanged<String> onSubmit;
  final String initial;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: initial,
      onFieldSubmitted: onSubmit,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
          isDense: true,
          hintText: context.l10n.partnersSearchHint,
          prefixIcon: const Icon(Icons.search)),
    );
  }
}

class _Pager extends StatelessWidget {
  const _Pager();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, s) {
        final cubit = context.read<PartnerListCubit>();
        return HanioPager(
          page: s.page,
          pageSize: s.pageSize,
          total: s.total,
          noun: context.l10n.partnersPagerNoun,
          onPage: (n) {
            // Yeni sayfa listenin basindan baslasin.
            final pos = Scrollable.maybeOf(context)?.position;
            if (pos != null && pos.hasPixels) pos.jumpTo(0);
            cubit.setPage(n);
          },
        );
      },
    );
  }
}

// =========================================================== WEB

class _WebView extends StatelessWidget {
  const _WebView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<PartnerListCubit, PartnerListState>(
      builder: (context, state) {
        final cubit = context.read<PartnerListCubit>();
        final rows = <Widget>[];
        if (state.status == PartnerListStatus.loading && state.items.isEmpty) {
          rows.add(const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(child: CircularProgressIndicator())));
        } else if (state.status == PartnerListStatus.error) {
          rows.add(Padding(
              padding: const EdgeInsets.only(top: 60),
              child: HanioError(message: state.error, onRetry: cubit.load)));
        } else if (state.items.isEmpty) {
          rows.add(Padding(
            padding: const EdgeInsets.only(top: 30),
            child: state.q.isNotEmpty || state.filter != 'all'
                ? HanioNoResults(onClear: cubit.clearFilters)
                : HanioEmptyState(
                    icon: Icons.people_outline,
                    title: context.l10n.partnersEmptyTitle,
                    subtitle: context.l10n.partnersEmptySubtitle,
                    action: HanioButton(context.l10n.partnersNewButton,
                        icon: Icons.add,
                        onPressed: () => context.goNewPartner()),
                  ),
          ));
        } else {
          for (var i = 0; i < state.items.length; i++) {
            rows.add(_WebPartnerCard(
                partner: state.items[i],
                overdue: PartnerListState.overdueAmount(state.items[i])));
            if (i != state.items.length - 1) {
              rows.add(const SizedBox(height: 12));
            }
          }
          if (state.total > state.pageSize) {
            rows
              ..add(const SizedBox(height: 16))
              ..add(const _Pager());
          }
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 44),
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.l10n.partnersListTitle,
                    style: context.type.display),
                const SizedBox(height: 3),
                Text(context.l10n.partnersListCount(state.total),
                    style: context.type.body.copyWith(color: p.ink3)),
              ]),
              const Spacer(),
              SizedBox(
                  width: 240,
                  child: _SearchField(
                      key: ValueKey('partner-q-${state.q}'),
                      initial: state.q,
                      onSubmit: cubit.search)),
              const SizedBox(width: 8),
              ImportExportMenu(
                  basePath: '/customers',
                  fileBase: 'partnerler',
                  onImported: cubit.load),
              const SizedBox(width: 8),
              HanioButton(context.l10n.partnersNewButtonWide,
                  icon: Icons.add, onPressed: () => context.goNewPartner()),
            ]),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: HanioFilterChips(
                filters: _filterChips(context, state),
                selected: state.filter,
                onSelect: cubit.setFilter,
              ),
            ),
            const SizedBox(height: 16),
            ...rows,
          ],
        );
      },
    );
  }
}

/// Prototip web karti: tek satir — avatar, ad/yetkili, net bakiye, cipler.
class _WebPartnerCard extends StatelessWidget {
  const _WebPartnerCard({required this.partner, required this.overdue});
  final Map<String, dynamic> partner;

  /// Vadesi gecmis toplam (TRY); 0 ise rozet yok.
  final double overdue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (partner['name'] ?? '').toString();
    final contact = _contactLine(partner);
    final net = PartnerNet.of(partner);
    return HanioCard(
      radius: HanioScale.rowRadius,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      onTap: () => context.goPartnerDetail('${partner['id']}'),
      child: Row(children: [
        HanioAvatar(name, size: 52),
        const SizedBox(width: 18),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.title),
            if (contact.isNotEmpty) ...[
              const SizedBox(height: 3),
              Row(children: [
                Icon(Icons.person_outline, size: 14, color: p.ink3),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(contact,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySm.copyWith(color: p.ink3)),
                ),
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 18),
        Text(net.labeledText(context.l10n),
            style: context.type.subtitle.copyWith(color: net.color(p))),
        const SizedBox(width: 22),
        SizedBox(
          width: 104,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              ...partnerRoleChips(context.l10n, partner),
              if (overdue > 0) PartnerDebtorChip(amount: overdue),
            ],
          ),
        ),
      ]),
    );
  }
}
