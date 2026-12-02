import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../data/bundle_pricing.dart';
import '../../data/bundle_repository.dart';
import '../../../../l10n/l10n.dart';

/// Paket ozet hesabi (liste/detay kartlari icin).
class BundleSummary {
  BundleSummary(Map<String, dynamic> b, FxTable fx)
      : lines = bundleLinesOf(b),
        currency = (b['currency'] ?? 'TRY').toString(),
        price = parseNum(b['price']) ?? 0 {
    listTotal = bundleListTotal(lines, currency, fx);
  }

  final List<BundleLine> lines;
  final String currency;
  final double price;
  late final double listTotal;

  double get savingPct => bundleSavingPct(listTotal, price);
  int get productCount => lines.length;
  double get pieceCount => lines.fold(0.0, (s, l) => s + l.quantity);
}

/// Paket ikonu (kare, tint zeminli).
class BundleAvatar extends StatelessWidget {
  const BundleAvatar({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          color: p.accentBg, borderRadius: BorderRadius.circular(size * .3)),
      child: Icon(Icons.inventory_2_outlined,
          size: size * .48, color: p.accentInk),
    );
  }
}

/// Liste toplamina gore avantaj/zam rozeti. Fark yoksa gorunmez.
class SavingBadge extends StatelessWidget {
  const SavingBadge({super.key, required this.pct, this.large = false});
  final double pct;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (pct.abs() < 0.05) return const SizedBox.shrink();
    final saving = pct > 0;
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: large ? 10 : 8, vertical: large ? 4 : 2),
      decoration: BoxDecoration(
        color: saving ? p.primaryTint : p.dangerBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        saving
            ? context.l10n.bundlesSavingBadge(pctLabel(pct))
            : context.l10n.bundlesOverListBadge(pctLabel(-pct)),
        style: (large ? context.type.label : context.type.caption).copyWith(
          fontWeight: FontWeight.w800,
          color: saving ? p.primaryInk : p.danger,
        ),
      ),
    );
  }
}

/// "3 ürün · 7 parça" alt satiri.
String bundleCountLabel(AppLocalizations l, BundleSummary s) =>
    l.bundlesCountLabel(s.productCount, qty(s.pieceCount));

/// Kategori bileseni rozeti: kalemin belirli bir urun degil, kategori hakki
/// oldugunu gosterir (urun teslimatta secilir).
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, this.label, this.muted = false});

  /// Bos ise "Kategori".
  final String? label;

  /// Gri rozet (ör. "Pasif"); varsayilan kategori rengi.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
          color: muted ? p.surfaceAlt : p.accentBg,
          borderRadius: BorderRadius.circular(999)),
      child: Text(label ?? context.l10n.bundlesCategoryBadge,
          style: context.type.micro.copyWith(
              fontWeight: FontWeight.w800,
              color: muted ? p.ink3 : p.accentInk)),
    );
  }
}
