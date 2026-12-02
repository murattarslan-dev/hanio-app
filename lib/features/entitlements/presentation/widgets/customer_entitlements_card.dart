import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/entitlement_repository.dart';
import '../../entitlements_module.dart';
import 'entitlement_deliver_dialog.dart';
import '../../../../l10n/l10n.dart';

/// Musteri profili: teslim edilmemis urun/kategori haklari ("30 Abutment",
/// "20 Abutment 3102") ve son teslimatlar (seri/lot numaralariyla).
/// Kendi verisini yukler; [reloadKey] degisince (profil yenilenince) tazelenir.
/// [onDelivered]: haktan teslimat sonrasi (ilgili siparisler degisti) — profil
/// yenilenir, kart da [reloadKey] uzerinden tazelenir.
class CustomerEntitlementsCard extends StatefulWidget {
  const CustomerEntitlementsCard(
      {super.key, required this.customerId, this.reloadKey, this.onDelivered});

  final String customerId;
  final Object? reloadKey;
  final VoidCallback? onDelivered;

  @override
  State<CustomerEntitlementsCard> createState() =>
      _CustomerEntitlementsCardState();
}

class _CustomerEntitlementsCardState extends State<CustomerEntitlementsCard> {
  final _repo = EntitlementRepository();
  List<Map<String, dynamic>> _ents = const [];
  List<Map<String, dynamic>> _deliveries = const [];
  bool _loading = true, _showCompleted = false;
  String? _error;
  final _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CustomerEntitlementsCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.reloadKey, widget.reloadKey) ||
        old.customerId != widget.customerId) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_error != null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await Future.wait([
        _repo.list(widget.customerId, includeCompleted: _showCompleted),
        _repo
            .deliveries(customerId: widget.customerId, limit: 5)
            .then((v) => v.items),
      ]);
      if (!mounted) return;
      setState(() {
        _ents = r[0];
        _deliveries = r[1];
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  Future<void> _deliver(Map<String, dynamic> e) async {
    final ok = await showEntitlementDeliverDialog(context,
        customerId: widget.customerId, entitlement: e);
    if (ok != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.entitlementsDelivered)));
    final cb = widget.onDelivered;
    cb == null ? _load() : cb();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      label: context.l10n.entitlementsCardTitle,
      action: Semantics(
        button: true,
        child: InkWell(
          onTap: () => context.goSerials(customerId: widget.customerId),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            // Dokunma hedefi en az 44 dp.
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Align(
                widthFactor: 1,
                child: Text(context.l10n.entitlementsSerialTrackingLink,
                    style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w700, color: p.primary)),
              ),
            ),
          ),
        ),
      ),
      child: _body(p),
    );
  }

  Widget _body(AppPalette p) {
    final l10n = context.l10n;
    if (_loading) {
      return const Padding(
          padding: EdgeInsets.all(12),
          child: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Row(children: [
        Icon(Icons.error_outline, size: 18, color: p.danger),
        const SizedBox(width: 8),
        Expanded(
          child: Text(l10n.entitlementsLoadError('$_error'),
              style: context.type.bodySm.copyWith(color: p.danger)),
        ),
        TextButton(onPressed: _load, child: Text(l10n.commonRetry)),
      ]);
    }
    final open =
        _ents.where((e) => (parseNum(e['remaining']) ?? 0) > 0).toList();
    final done =
        _ents.where((e) => (parseNum(e['remaining']) ?? 0) <= 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (open.isEmpty)
        Text(l10n.entitlementsNoOpen,
            style: context.type.bodySm.copyWith(color: p.ink3))
      else
        for (var i = 0; i < open.length; i++)
          _row(p, open[i], divider: i != open.length - 1),
      if (_showCompleted && done.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(l10n.entitlementsCompleted,
            style: context.type.caption.copyWith(fontWeight: FontWeight.w800)),
        for (var i = 0; i < done.length; i++)
          _row(p, done[i], divider: i != done.length - 1),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () {
            setState(() => _showCompleted = !_showCompleted);
            _load();
          },
          child: Text(_showCompleted
              ? l10n.entitlementsHideCompleted
              : l10n.entitlementsShowCompleted),
        ),
      ),
      if (_deliveries.isNotEmpty) ...[
        Divider(height: 18, color: p.line),
        Text(l10n.entitlementsRecentDeliveries,
            style: context.type.caption.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        for (final d in _deliveries) _deliveryRow(p, d),
      ],
    ]);
  }

  Widget _row(AppPalette p, Map<String, dynamic> e, {required bool divider}) {
    final key = '${e['key']}';
    final total = parseNum(e['total']) ?? 0;
    final rem = parseNum(e['remaining']) ?? 0;
    final delivered = parseNum(e['delivered']) ?? 0;
    final unit = (e['unit'] ?? '').toString();
    final isCat = e['kind'] == 'category';
    final dps = [
      for (final d in (e['delivered_products'] as List? ?? const []))
        Map<String, dynamic>.from(d as Map)
    ];
    final lines = [
      for (final l in (e['lines'] as List? ?? const []))
        Map<String, dynamic>.from(l as Map)
    ];
    final open = _expanded.contains(key);
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: divider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Semantics(
              button: lines.isNotEmpty,
              expanded: lines.isEmpty ? null : open,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: lines.isEmpty
                    ? null
                    : () => setState(() =>
                        open ? _expanded.remove(key) : _expanded.add(key)),
                child: Row(children: [
                  // Acilir satir oldugu belli olsun (siparis dokumu).
                  if (lines.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(open ? Icons.expand_less : Icons.expand_more,
                          size: 20, color: p.ink3),
                    ),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('${qty(rem)} $unit ${e['name']}',
                                    style: context.type.body
                                        .copyWith(fontWeight: FontWeight.w800)),
                                HanioChip(
                                    isCat
                                        ? l10n.entitlementsKindCategory
                                        : l10n.entitlementsKindProduct,
                                    tone: isCat
                                        ? HanioTone.amber
                                        : HanioTone.neutral),
                                if (!isCat &&
                                    (e['product']?['tracking'] ?? 'none') !=
                                        'none')
                                  HanioChip(
                                      trackingLabel(
                                          '${e['product']['tracking']}'),
                                      tone: HanioTone.teal,
                                      icon: Icons.qr_code_2),
                              ]),
                          const SizedBox(height: 3),
                          Text(
                              l10n.entitlementsRowStats(
                                  qty(total), qty(delivered), qty(rem)),
                              style: context.type.caption),
                        ]),
                  ),
                ]),
              ),
            ),
          ),
          if (rem > 0)
            FilledButton.tonal(
              onPressed: () => _deliver(e),
              style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
              child: Text(l10n.entitlementsDeliverButton),
            ),
        ]),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: total > 0 ? (delivered / total).clamp(0.0, 1.0) : 0,
            minHeight: 5,
            backgroundColor: p.surfaceAlt,
            color: p.primary,
          ),
        ),
        if (dps.isNotEmpty) ...[
          const SizedBox(height: 7),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in dps)
              HanioChip('${d['name']} ×${qty(d['quantity'])}',
                  tone: HanioTone.teal),
          ]),
        ],
        if (open) ...[
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(children: [
                Icon(Icons.receipt_long_outlined, size: 14, color: p.ink3),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      trDate(l['order_date']),
                      if ((l['order_code'] ?? '').toString().isNotEmpty)
                        '${l['order_code']}',
                      if ((l['group_name'] ?? '').toString().isNotEmpty)
                        l10n.entitlementsPackage('${l['group_name']}'),
                    ].join(' · '),
                    style: context.type.caption.copyWith(color: p.ink2),
                  ),
                ),
                Text('${qty(l['remaining'])} / ${qty(l['quantity'])}',
                    style: context.type.caption
                        .copyWith(fontWeight: FontWeight.w700, color: p.ink2)),
              ]),
            ),
        ],
      ]),
    );
  }

  Widget _deliveryRow(AppPalette p, Map<String, dynamic> d) {
    final serials = [
      for (final s in (d['serials'] as List? ?? const []))
        Map<String, dynamic>.from(s as Map)
    ];
    final l10n = context.l10n;
    final nos = [
      for (final s in serials)
        (s['serial_no'] ?? '').toString().isNotEmpty
            ? '${s['serial_no']}'
            : l10n.entitlementsLotQtyLabel(
                '${s['lot_no']}', qty(s['quantity'])),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.local_shipping_outlined, size: 16, color: p.ink3),
        const SizedBox(width: 8),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                '${qty(d['quantity'])} × ${d['product_name'] ?? d['item_name'] ?? l10n.entitlementsProductFallback}',
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
            Text(
              [
                trDate(d['delivered_at']),
                if ((d['contact_name'] ?? '').toString().isNotEmpty)
                  '${d['contact_name']}',
                if (nos.isNotEmpty) nos.join(', '),
              ].join(' · '),
              style: context.type.caption,
            ),
          ]),
        ),
      ]),
    );
  }
}
