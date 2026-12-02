import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../orders/orders_module.dart';
import '../data/settings_repository.dart';
import '../logic/credit_entry.dart';
import '../../../l10n/l10n.dart';

/// Teklif hakki bakiyesi + hareket gecmisi. Kullanim satirina dokununca
/// ilgili teklifin detayina gider.
Future<void> showCreditHistory(BuildContext context, {required int balance}) {
  return showModalBottomSheet<void>(
    context: context,
    // Kok navigator: kabugun alttaki yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (sheet) => FractionallySizedBox(
      heightFactor: .8,
      child: _CreditHistory(
        balance: balance,
        onOpenOrder: (id) {
          Navigator.of(sheet).pop();
          context.goOrderDetail(id);
        },
      ),
    ),
  );
}

class _CreditHistory extends StatefulWidget {
  const _CreditHistory({required this.balance, required this.onOpenOrder});

  final int balance;
  final void Function(String orderId) onOpenOrder;

  @override
  State<_CreditHistory> createState() => _CreditHistoryState();
}

class _CreditHistoryState extends State<_CreditHistory> {
  static const _pageSize = 30;
  final _repo = SettingsRepository();
  final List<Map<String, dynamic>> _items = [];
  int _total = 0;
  int _page = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.creditHistory(page: _page + 1, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _page++;
        _items.addAll(r.items);
        _total = r.total;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = apiErrorMessage(e);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasMore = _items.length < _total;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.settingsCreditsTitle, style: context.type.subtitle),
          const SizedBox(height: 4),
          Text(context.l10n.settingsCreditsBalance(widget.balance),
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
        ]),
      ),
      Divider(height: 1, color: p.line),
      Expanded(
        child: _items.isEmpty
            ? Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : Text(_error ?? context.l10n.settingsCreditsEmpty,
                        style: TextStyle(color: p.ink3)),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  for (var i = 0; i < _items.length; i++)
                    _row(_items[i], last: i == _items.length - 1 && !hasMore),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!,
                          style: context.type.label.copyWith(
                              fontWeight: FontWeight.w400, color: p.danger)),
                    ),
                  if (hasMore)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Center(
                        child: _loading
                            ? const CircularProgressIndicator()
                            : TextButton(
                                onPressed: _loadMore,
                                child: Text(context.l10n.settingsCreditsMore)),
                      ),
                    ),
                ],
              ),
      ),
    ]);
  }

  Widget _row(Map<String, dynamic> m, {required bool last}) {
    final p = context.palette;
    final delta = (m['delta'] as num?)?.toInt() ?? 0;
    final usage = creditLinksOrder(m); // teklif kullanimi ya da iptal iadesi
    final (bg, fg) =
        delta > 0 ? (p.primaryTint, p.primaryInk) : (p.accentBg, p.accentInk);
    final when = dateTimeText(m['created_at']);
    final note = (m['note'] ?? '').toString();
    final sub = [
      if (usage) creditKindLabel(m['kind'] as String?),
      when,
      if (!usage && note.isNotEmpty) note,
    ].where((e) => e.isNotEmpty).join(' · ');
    final orderId = creditOrderId(m);

    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last
          ? null
          : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Icon(
              usage ? Icons.request_quote_outlined : Icons.add_card_outlined,
              size: 16,
              color: fg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(creditEntryTitle(m),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
            const SizedBox(height: 2),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption),
          ]),
        ),
        const SizedBox(width: 10),
        Text(creditDeltaText(delta),
            style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
        if (orderId != null) ...[
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 18, color: p.ink3),
        ],
      ]),
    );
    if (orderId == null) return row;
    return InkWell(onTap: () => widget.onOpenOrder(orderId), child: row);
  }
}
