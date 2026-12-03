import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/hub_inset.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../bundles_module.dart';
import '../data/bundle_repository.dart';
import '../logic/bundle_list_cubit.dart';
import 'widgets/bundle_ui.dart';
import '../../../l10n/l10n.dart';

class BundlesListPage extends StatelessWidget {
  const BundlesListPage({super.key, this.repository});

  /// Testlerde sahte depo verilir; bos ise `BundleRepository()`.
  final BundleRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BundleListCubit(repository ?? BundleRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<BundleListCubit>().refresh(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

/// Arama kutusu; anahtar arama metnine bagli (temizlenince kutu da bosalir).
class _Search extends StatelessWidget {
  const _Search();
  @override
  Widget build(BuildContext context) {
    final q = context.select((BundleListCubit c) => c.state.q);
    return TextFormField(
      key: ValueKey('bundle-q-$q'),
      initialValue: q,
      textInputAction: TextInputAction.search,
      onFieldSubmitted: (v) => context.read<BundleListCubit>().load(v.trim()),
      decoration: InputDecoration(
          isDense: true,
          hintText: context.l10n.bundlesSearchHint,
          prefixIcon: const Icon(Icons.search)),
    );
  }
}

/// Mobil liste alt boslugu: hub (varsa) + guvenli alan; sabit 116 yerine.
double _listBottom(BuildContext context) {
  final hub = HubInset.of(context);
  return hub > 0 ? hub + 24 : 24 + MediaQuery.viewPaddingOf(context).bottom;
}

/// Bos liste: arama aktifse "Sonuç yok" + temizle; degilse ilk paket CTA.
Widget _empty(BuildContext context, BundleListState state) => state.q.isNotEmpty
    ? HanioNoResults(
        subtitle: context.l10n.bundlesNoResultsSubtitle,
        onClear: () => context.read<BundleListCubit>().load(''))
    : _emptyBox(context);

// ------------------------------------------------------------- DESKTOP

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
          Text(context.l10n.bundlesListTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<BundleListCubit, BundleListState>(
              builder: (_, s) => Text(context.l10n.bundlesListCount(s.total),
                  style: context.type.caption)),
          const Spacer(),
          const SizedBox(width: 240, child: _Search()),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: () => context.goNewBundle(),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.bundlesNewButton)),
        ]),
      ),
      const Expanded(child: _Table()),
      const Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: _Pager(compact: false)),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<BundleListCubit, BundleListState>(
      builder: (context, state) {
        if (state.status == BundleListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == BundleListStatus.error) {
          return _errBox(context, state.error);
        }
        if (state.items.isEmpty) {
          return Center(
              child: SizedBox(width: 420, child: _empty(context, state)));
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: context.type.micro
                    .copyWith(fontWeight: FontWeight.w700, letterSpacing: .4)));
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
                  head(context.l10n.bundlesColBundle, 4),
                  head(context.l10n.bundlesColContents, 3),
                  head(context.l10n.bundlesColListTotal, 2, r: true),
                  head(context.l10n.bundlesColPrice, 2, r: true),
                  const SizedBox(width: 34),
                ]),
              ),
              Expanded(
                child: ListView.separated(
                  // Sayfa/arama degisince liste basa doner.
                  key: ValueKey('bundles-${state.page}-${state.q}'),
                  itemCount: state.items.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: p.line),
                  itemBuilder: (_, i) => _row(context, state, state.items[i]),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(
      BuildContext context, BundleListState state, Map<String, dynamic> m) {
    final p = context.palette;
    final s = BundleSummary(m, state.fx);
    final active = m['is_active'] != false;
    return InkWell(
      onTap: () => context.goBundleDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
            flex: 4,
            child: Row(children: [
              const BundleAvatar(size: 40),
              const SizedBox(width: 11),
              Flexible(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text((m['name'] ?? '').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: active ? p.onSurface : p.ink3)),
                        ),
                        if (!active) ...[
                          const SizedBox(width: 6),
                          _passive(context, p)
                        ],
                      ]),
                      if ((m['code'] ?? '').toString().isNotEmpty)
                        Text(m['code'].toString(), style: context.type.caption),
                    ]),
              ),
            ]),
          ),
          Expanded(
            flex: 3,
            child: Text(
              s.lines.map((l) => '${qty(l.quantity)}× ${l.name}').join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.label.copyWith(fontWeight: FontWeight.w400),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(money(s.listTotal, currency: s.currency),
                textAlign: TextAlign.right,
                style: context.type.label
                    .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
          ),
          Expanded(
            flex: 2,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(s.price, currency: s.currency),
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: p.onSurface)),
              const SizedBox(height: 3),
              SavingBadge(pct: s.savingPct),
            ]),
          ),
          SizedBox(
              width: 34,
              child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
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
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: () => context.goNewBundle())],
        child: const Column(children: [
          Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 8), child: _Search()),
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
    return BlocBuilder<BundleListCubit, BundleListState>(
      builder: (context, state) {
        if (state.status == BundleListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final cubit = context.read<BundleListCubit>();
        final bottom = _listBottom(context);
        final Widget list;
        if (state.status == BundleListStatus.error) {
          list = ListView(
              padding: EdgeInsets.fromLTRB(16, 40, 16, bottom),
              children: [_errBox(context, state.error)]);
        } else if (state.items.isEmpty) {
          list = ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
              children: [_empty(context, state)]);
        } else {
          list = ListView.builder(
            // Sayfa/arama degisince liste basa doner.
            key: ValueKey('bundles-${state.page}-${state.q}'),
            padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
            itemCount: state.items.length + 1,
            itemBuilder: (_, i) {
              if (i == state.items.length) {
                return const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: _Pager(compact: true));
              }
              return _card(context, state, state.items[i]);
            },
          );
        }
        return RefreshIndicator(onRefresh: cubit.refresh, child: list);
      },
    );
  }

  Widget _card(
      BuildContext context, BundleListState state, Map<String, dynamic> m) {
    final p = context.palette;
    final s = BundleSummary(m, state.fx);
    final active = m['is_active'] != false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16), boxShadow: p.shadowSm),
        child: Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: p.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.goBundleDetail('${m['id']}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const BundleAvatar(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: Text((m['name'] ?? '').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.type.button.copyWith(
                                          color:
                                              active ? p.onSurface : p.ink3)),
                                ),
                                if (!active) ...[
                                  const SizedBox(width: 6),
                                  _passive(context, p)
                                ],
                              ]),
                              const SizedBox(height: 3),
                              Text(bundleCountLabel(context.l10n, s),
                                  style: context.type.caption),
                            ]),
                      ),
                      const SizedBox(width: 10),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(money(s.price, currency: s.currency),
                                style: context.type.body
                                    .copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            SavingBadge(pct: s.savingPct),
                          ]),
                    ]),
                    if (s.lines.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final l in s.lines.take(4))
                          _pill(p, '${qty(l.quantity)}× ${l.name}'),
                        if (s.lines.length > 4)
                          _pill(p, '+${s.lines.length - 4}'),
                      ]),
                    ],
                  ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(AppPalette p, String t) => Container(
        constraints: const BoxConstraints(maxWidth: 200),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HanioType(p)
                .caption
                .copyWith(fontWeight: FontWeight.w700, color: p.ink2)),
      );
}

// ------------------------------------------------------------- shared

Widget _passive(BuildContext context, AppPalette p) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
          color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
      child: Text(context.l10n.bundlesStatusPassive,
          style: HanioType(p).micro.copyWith(fontWeight: FontWeight.w800)),
    );

Widget _emptyBox(BuildContext context) {
  final p = context.palette;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
    decoration: BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: p.line2),
    ),
    child: Column(children: [
      const BundleAvatar(size: 52),
      const SizedBox(height: 12),
      Text(context.l10n.bundlesEmptyTitle, style: context.type.title),
      const SizedBox(height: 5),
      Text(
        context.l10n.bundlesEmptySubtitle,
        textAlign: TextAlign.center,
        style: context.type.bodySm.copyWith(color: p.ink3, height: 1.4),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: () => context.goNewBundle(),
        icon: const Icon(Icons.add, size: 18),
        label: Text(context.l10n.bundlesEmptyAction),
      ),
    ]),
  );
}

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 34),
      const SizedBox(height: 10),
      Text(err ?? context.l10n.bundlesErrorFallback,
          style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<BundleListCubit>().load(),
          child: Text(context.l10n.commonRetry)),
    ]),
  );
}

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BundleListCubit, BundleListState>(
      builder: (context, s) {
        if (s.total <= s.pageSize) return const SizedBox.shrink();
        return HanioPager(
          page: s.page,
          pageSize: s.pageSize,
          total: s.total,
          noun: compact ? '' : context.l10n.bundlesPagerNoun,
          onPage: context.read<BundleListCubit>().setPage,
        );
      },
    );
  }
}
