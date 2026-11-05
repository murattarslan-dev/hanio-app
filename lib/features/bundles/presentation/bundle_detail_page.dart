import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../products/products_module.dart';
import '../bundles_module.dart';
import '../data/bundle_pricing.dart';
import '../data/bundle_repository.dart';
import '../logic/bundle_detail_cubit.dart';
import 'widgets/bundle_ui.dart';

class BundleDetailPage extends StatelessWidget {
  const BundleDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BundleDetailCubit(BundleRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<BundleDetailCubit>().load(),
        child: _View(id: id),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.id});
  final String id;

  /// Paket silinmez: pasife alinir / aktiflesir. Pasif urun iceren paket
  /// aktiflestirilemez; pencere urunu cikarmak icin duzenlemeye yonlendirir.
  Future<void> _toggleActive(
      BuildContext context, Map<String, dynamic> b) async {
    final cubit = context.read<BundleDetailCubit>();
    final passive = b['is_active'] == false;
    final blocked = passiveProductsOf(b);
    if (passive && blocked.isNotEmpty) {
      final edit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Paket aktifleştirilemez'),
          content: Text('Pakette pasif ürün var: ${blocked.join(', ')}.\n\n'
              'Paketi aktifleştirmek için önce bu ürünü paketten çıkarın ya da ürünü yeniden aktifleştirin.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Kapat')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Paketi düzenle')),
          ],
        ),
      );
      if (edit == true && context.mounted) context.goEditBundle(id);
      return;
    }
    final ok = await confirmAction(
      context,
      title:
          passive ? 'Paket aktifleştirilsin mi?' : 'Paket pasife alınsın mı?',
      message: passive
          ? 'Paket yeniden teklif oluştururken listelenir.'
          : 'Pasif paket teklif oluştururken listelenmez. Bu paketin eklendiği '
              'teklifler etkilenmez; "Aktifleştir" ile yeniden açabilirsin.',
      confirmLabel: passive ? 'Aktifleştir' : 'Pasife al',
      destructive: !passive,
    );
    if (!ok || !context.mounted) return;
    final err = await cubit.setActive(passive);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ??
            (passive ? 'Paket aktifleştirildi' : 'Paket pasife alındı'))));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BundleDetailCubit, BundleDetailState>(
      builder: (context, state) {
        final loaded = state.status == BundleDetailStatus.loaded;
        final cubit = context.read<BundleDetailCubit>();
        final name = loaded ? (state.bundle['name'] ?? '').toString() : '';
        final actions = loaded
            ? [
                IconButton(
                    tooltip: 'Düzenle',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => context.goEditBundle(id)),
                IconButton(
                  tooltip: state.bundle['is_active'] == false
                      ? 'Aktifleştir'
                      : 'Pasife al',
                  icon: Icon(state.bundle['is_active'] == false
                      ? Icons.check_circle_outline
                      : Icons.block),
                  onPressed: () => _toggleActive(context, state.bundle),
                ),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          BundleDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          BundleDetailStatus.error =>
            HanioError(message: state.error, onRetry: cubit.load),
          BundleDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final p = context.palette;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(
                    tooltip: 'Paketler',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.goBundles()),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(name.isEmpty ? 'Paket' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return ShellTitle(
          title: name.isEmpty ? null : name,
          child: Scaffold(
              body: Column(children: [
            PageActionBar(actions: actions),
            Expanded(
                child: loaded
                    ? RefreshIndicator(onRefresh: cubit.load, child: body)
                    : body)
          ])),
        );
      },
    );
  }

  // --------------------------------------------------------------- content

  Widget _content(BuildContext context, BundleDetailState state) {
    final p = context.palette;
    final b = state.bundle;
    final s = BundleSummary(b, state.fx);
    final desc = (b['description'] ?? '').toString();
    final blocked = passiveProductsOf(b);

    final profile = _card(p,
        child: Column(children: [
          const BundleAvatar(size: 64),
          const SizedBox(height: 12),
          Text((b['name'] ?? '').toString(),
              textAlign: TextAlign.center, style: context.type.headline),
          if ((b['code'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(b['code'].toString(),
                style: context.type.bodySm.copyWith(color: p.ink3)),
          ],
          const SizedBox(height: 10),
          Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                b['is_active'] != false
                    ? _chip(p, 'Aktif', p.primaryTint, p.primaryInk)
                    : _chip(p, 'Pasif', p.surfaceAlt, p.ink3),
                _chip(p, bundleCountLabel(s), p.surfaceAlt, p.ink2),
              ]),
          if (blocked.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: p.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pakette pasif ürün var: ${blocked.join(', ')}. Paket bu ürün çıkarılana kadar pasif kalır.',
                    style: context.type.label.copyWith(
                        height: 1.35,
                        color: p.danger,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.goEditBundle(id),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Düzenle'),
            ),
          ),
        ]));

    // Kur hatasi "kur yok" gibi gorunmesin: doviz kalemi varsa uyari + tekrar dene.
    final fxFailed = state.fx.error != null &&
        s.lines
            .any((l) => l.currency.toUpperCase() != s.currency.toUpperCase());
    final pricing = !fxFailed
        ? _priceCard(p, s)
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _priceCard(p, s),
            const SizedBox(height: 8),
            Text(
                'Kurlar yüklenemedi (${state.fx.error}); liste toplamı çevrilmeden hesaplandı.',
                style: context.type.caption.copyWith(color: p.danger)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: () => context.read<BundleDetailCubit>().load(),
                  child: const Text('Tekrar dene')),
            ),
          ]);
    final components = _componentsCard(context, p, s, state.fx);
    final descCard = desc.isEmpty
        ? null
        : _card(p,
            label: 'Açıklama',
            child:
                Text(desc, style: context.type.bodySm.copyWith(height: 1.55)));

    if (isWide(context)) {
      return ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          width: 340,
                          child: Column(children: [
                            profile,
                            const SizedBox(height: 12),
                            pricing
                          ])),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(children: [
                          components,
                          if (descCard != null) ...[
                            const SizedBox(height: 12),
                            descCard
                          ],
                        ]),
                      ),
                    ]),
              ),
            ),
          ]);
    }
    // HanioBody: alt bosluk hub/guvenli alana gore, her zaman kaydirilabilir.
    return HanioBody(gap: 12, children: [
      profile,
      pricing,
      components,
      if (descCard != null) descCard,
    ]);
  }

  Widget _priceCard(AppPalette p, BundleSummary s) {
    final diff = s.listTotal - s.price;
    return _card(p,
        label: 'Fiyat',
        child: Column(children: [
          _infoRow(
              p, 'Liste toplamı', money(s.listTotal, currency: s.currency)),
          if (diff.abs() >= 0.005)
            _infoRow(p, diff > 0 ? 'Paket indirimi' : 'Liste üzeri fark',
                '${diff > 0 ? '−' : '+'}${money(diff.abs(), currency: s.currency)}',
                valueColor: diff > 0 ? p.primaryInk : p.danger),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Paket fiyatı',
                          style: HanioType(p).bodySm.copyWith(color: p.ink3)),
                      Text('KDV hariç',
                          style: HanioType(p)
                              .micro
                              .copyWith(fontWeight: FontWeight.w400)),
                    ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(money(s.price, currency: s.currency),
                    style: HanioType(p).kpi.copyWith(letterSpacing: -.3)),
                const SizedBox(height: 3),
                SavingBadge(pct: s.savingPct, large: true),
              ]),
            ]),
          ),
        ]));
  }

  Widget _componentsCard(
      BuildContext context, AppPalette p, BundleSummary s, FxTable fx) {
    return _card(p,
        label: 'Paket içeriği',
        child: Column(children: [
          for (var i = 0; i < s.lines.length; i++)
            _componentRow(context, p, s.lines[i], s.currency, fx,
                last: i == s.lines.length - 1),
          if (s.lines.isEmpty)
            Text('Bileşen yok', style: TextStyle(color: p.ink3)),
        ]));
  }

  Widget _componentRow(
      BuildContext context, AppPalette p, BundleLine l, String cur, FxTable fx,
      {bool last = false}) {
    final unit = l.unitIn(cur, fx);
    final foreign = l.currency.toUpperCase() != cur.toUpperCase();
    return InkWell(
      // Kategori bileseninin urun sayfasi yok (urun teslimatta secilir).
      onTap: l.category != null
          ? null
          : () => context.goProductDetail(l.productId),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: last
            ? null
            : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 40),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
                color: p.primaryTint, borderRadius: BorderRadius.circular(9)),
            child: Text('${qty(l.quantity)}×',
                textAlign: TextAlign.center,
                style: context.type.label.copyWith(
                    fontWeight: FontWeight.w800, color: p.primaryInk)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (l.category != null) ...[
                  const CategoryBadge(),
                  const SizedBox(width: 6)
                ],
                if (l.isPassive) ...[
                  const CategoryBadge(label: 'Pasif', muted: true),
                  const SizedBox(width: 6)
                ],
                Flexible(
                  child: Text(l.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySm.copyWith(
                          fontWeight: FontWeight.w700, color: p.onSurface)),
                ),
              ]),
              const SizedBox(height: 2),
              Text(
                l.category != null
                    ? 'Ort. ${money(unit, currency: cur)} / ${l.unit} · ürün teslimatta seçilir'
                    : foreign
                        ? '${money(unit, currency: cur)} / ${l.unit}  ·  ${money(l.listPrice, currency: l.currency)}'
                        : '${money(unit, currency: cur)} / ${l.unit}',
                style: context.type.caption,
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Text(money(unit * l.quantity, currency: cur),
              style: context.type.bodySm.copyWith(fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  // --------------------------------------------------------------- pieces

  Widget _card(AppPalette p, {String? label, required Widget child}) =>
      Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        padding: const EdgeInsets.all(18),
        child: label == null
            ? child
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label.toUpperCase(),
                    style: HanioType(p).caption.copyWith(
                        fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                const SizedBox(height: 8),
                child,
              ]),
      );

  Widget _infoRow(AppPalette p, String label, String value,
          {Color? valueColor}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: HanioType(p).bodySm.copyWith(color: p.ink3))),
          Text(value,
              style: HanioType(p).bodySm.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? p.onSurface)),
        ]),
      );

  Widget _chip(AppPalette p, String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: HanioType(p)
                .caption
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      );
}
