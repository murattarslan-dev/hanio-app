import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/cost_update_repository.dart';
import '../../logic/cost_updates.dart';

/// Alis sonrasi urun karti maliyeti guncelleme paneli. Her urun icin kart
/// maliyeti ile faturadaki alis fiyati yan yana, fark ve yuzde; yalniz farki
/// olanlar secili baslar. Donus: guncellenen urun sayisi (vazgecilirse null).
///
/// [plan] verilirse (alis sonrasi otomatik oneri) panel tekrar yuklemez.
/// [load] / [apply] testte sahte veri icin; varsayilan [CostUpdateRepository].
Future<int?> showCostUpdateSheet(
  BuildContext context, {
  required String orderId,
  CostUpdatePlan? plan,
  Future<CostUpdatePlan> Function()? load,
  Future<int> Function(Map<String, dynamic> body)? apply,
}) {
  return showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => CostUpdateSheet(
      initial: plan,
      load: load ?? () => CostUpdateRepository().plan(orderId),
      apply: apply ?? (b) => CostUpdateRepository().apply(b),
    ),
  );
}

class CostUpdateSheet extends StatefulWidget {
  const CostUpdateSheet(
      {super.key, this.initial, required this.load, required this.apply});

  final CostUpdatePlan? initial;
  final Future<CostUpdatePlan> Function() load;
  final Future<int> Function(Map<String, dynamic> body) apply;

  @override
  State<CostUpdateSheet> createState() => _CostUpdateSheetState();
}

class _CostUpdateSheetState extends State<CostUpdateSheet> {
  CostUpdatePlan? _plan;
  String? _loadError;
  Set<String> _selected = {};
  bool _saving = false;

  /// Panel ici hata (SnackBar panelin arkasinda kalir).
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    if (p != null) {
      _setPlan(p);
    } else {
      _fetch();
    }
  }

  void _setPlan(CostUpdatePlan p) {
    _plan = p;
    _selected = defaultCostSelection(p.lines);
  }

  Future<void> _fetch() async {
    setState(() {
      _loadError = null;
      _plan = null;
    });
    try {
      final p = await widget.load();
      if (mounted) setState(() => _setPlan(p));
    } catch (e) {
      if (mounted) setState(() => _loadError = apiErrorMessage(e));
    }
  }

  Future<void> _save() async {
    final plan = _plan;
    if (plan == null || _selected.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final n = await widget.apply(costUpdateBody(plan.lines, _selected));
      if (mounted) Navigator.of(context).pop(n);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final plan = _plan;
    final Widget body;
    if (_loadError != null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: HanioError(message: _loadError, onRetry: _fetch),
      );
    } else if (plan == null) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (plan.lines.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.only(top: 8),
        child: HanioEmptyState(
          icon: Icons.inventory_2_outlined,
          title: l.ordersCostUpdateEmptyTitle,
          subtitle: l.ordersCostUpdateEmptySubtitle,
        ),
      );
    } else {
      final allSelected = _selected.length == plan.lines.length;
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            plan.code.isEmpty
                ? l.ordersCostUpdateIntroNoCode
                : l.ordersCostUpdateIntro(plan.code),
            style: context.type.bodySm.copyWith(color: p.ink2, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: _saving
                  ? null
                  : () => setState(() => _selected = allSelected
                      ? <String>{}
                      : {for (final x in plan.lines) x.productId}),
              child: Text(allSelected
                  ? l.ordersCostUpdateClearSelection
                  : l.ordersCostUpdateSelectAll),
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: plan.lines.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final line = plan.lines[i];
                return CostUpdateTile(
                  line: line,
                  selected: _selected.contains(line.productId),
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => v
                          ? _selected.add(line.productId)
                          : _selected.remove(line.productId)),
                );
              },
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: context.type.bodySm.copyWith(color: p.danger)),
          ],
          const SizedBox(height: 12),
          HanioButton(
            l.ordersCostUpdateApply(_selected.length),
            icon: Icons.price_check,
            expand: true,
            loading: _saving,
            onPressed: _selected.isEmpty ? null : _save,
          ),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.ordersCostUpdateTitle, style: context.type.title),
          const SizedBox(height: 8),
          Flexible(child: body),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l.commonCancelForm),
          ),
        ],
      ),
    );
  }
}

/// Bir urunun satiri: secim kutusu, kart maliyeti -> fatura fiyati, fark.
class CostUpdateTile extends StatelessWidget {
  const CostUpdateTile(
      {super.key,
      required this.line,
      required this.selected,
      required this.onChanged});

  final CostUpdateLine line;
  final bool selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final sub = [
      if (line.sku.isNotEmpty) line.sku,
      l.ordersCostUpdateQuantity(qty(line.quantity), line.unit),
      if (!line.isActive) l.ordersCostUpdateInactive,
    ].join(' · ');
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? p.primary : p.line2),
      ),
      // Zeminli kartin icindeki ListTile: dalga/zemin kartin altinda kalmasin.
      child: Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          value: selected,
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(line.productName,
              style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sub, style: context.type.caption),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l.ordersCostUpdateCurrent(money(line.currentCost,
                        currency: line.currentCurrency)),
                    style: context.type.bodySm.copyWith(color: p.ink2),
                  ),
                  Icon(Icons.arrow_forward, size: 14, color: p.ink3),
                  Text(
                    l.ordersCostUpdateNew(
                        money(line.newCost, currency: line.newCurrency)),
                    style: context.type.bodySm.copyWith(
                        color: p.onSurface, fontWeight: FontWeight.w700),
                  ),
                  _DiffBadge(line: line),
                ],
              ),
              if (line.converted) ...[
                const SizedBox(height: 4),
                Text(
                  _invoicePriceText(l, line),
                  style: context.type.caption,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DiffBadge extends StatelessWidget {
  const _DiffBadge({required this.line});
  final CostUpdateLine line;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final trend = costTrend(line);
    final String text;
    final Color fg, bg;
    if (line.currencyChanges) {
      text = l.ordersCostUpdateCurrencyChange(
          line.currentCurrency, line.newCurrency);
      fg = p.accentInk;
      bg = p.accentBg;
    } else if (trend == 0) {
      text = l.ordersCostUpdateNoDiff;
      fg = p.ink2;
      bg = p.surfaceAlt2;
    } else if (line.diffPct == null) {
      text = l.ordersCostUpdateFirstCost;
      fg = p.primaryInk;
      bg = p.primaryTint;
    } else {
      final pct = line.diffPct!;
      text = '${pct > 0 ? '+' : ''}%${qty(pct)}';
      // Maliyet artisi kar marjini dusurur: tehlike rengi.
      fg = trend > 0 ? p.danger : p.primaryInk;
      bg = trend > 0 ? p.dangerBg : p.primaryTint;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text,
          style: context.type.caption
              .copyWith(color: fg, fontWeight: FontWeight.w800)),
    );
  }
}

/// Kurlu satirin alt metni: kurun tarihi (onay gunu ya da oncesi) yaniyla;
/// onay tarihinde kur yoksa API'nin kullandigi en guncel kur oldugu soylenir.
String _invoicePriceText(AppLocalizations l, CostUpdateLine line) {
  final price = money(line.unitPrice, currency: line.priceCurrency);
  final rate = qty(line.fxRate);
  final date = dayText(line.rateDate);
  if (date.isEmpty) return l.ordersCostUpdateInvoicePrice(price, rate);
  return line.rateFallback
      ? l.ordersCostUpdateInvoicePriceFallback(price, date, rate)
      : l.ordersCostUpdateInvoicePriceDated(price, date, rate);
}
