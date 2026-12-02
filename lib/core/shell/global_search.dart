import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/orders/orders_module.dart';
import '../../l10n/l10n.dart';
import '../../features/partners/partners_module.dart';
import '../../features/payments/payments_module.dart';
import '../../features/products/products_module.dart';
import '../analytics/ux_metrics.dart';
import '../di/locator.dart';
import '../network/api_error.dart';
import '../network/dio_client.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Tek kutudan arama: musteri/tedarikci, siparis (kod/musteri), urun
/// (ad/stok kodu/barkod) ve tahsilat/odeme (kod). Sunucuda `q` ile aranir;
/// her grup ilk 5 sonucu gosterir. Sonuca dokununca modulun detayina gider.
Future<void> showGlobalSearch(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => _GlobalSearchDialog(outer: context),
  );
}

/// Arama grubunun tanimi (uc nokta + satir bicimi + gezinme).
class _Group {
  const _Group(
      this.title, this.icon, this.path, this.titleOf, this.subOf, this.open);
  final String Function(AppLocalizations) title;
  final IconData icon;
  final String path;
  final String Function(Map<String, dynamic>) titleOf;
  final String Function(Map<String, dynamic>) subOf;
  final void Function(BuildContext, String id) open;
}

String _s(Object? v) => (v ?? '').toString();

final _groups = <_Group>[
  _Group(
    (l) => l.coreSearchGroupPartners,
    Icons.people_alt_outlined,
    '/customers',
    (m) => _s(m['name']),
    (m) =>
        [_s(m['phone']), _s(m['city'])].where((e) => e.isNotEmpty).join(' · '),
    (c, id) => c.goPartnerDetail(id),
  ),
  _Group(
    (l) => l.coreSearchGroupOrders,
    Icons.receipt_long_outlined,
    '/orders',
    (m) => _s(m['code']),
    (m) => [
      _s(m['customer_name']),
      if (m['grand_total'] != null)
        money(m['grand_total'],
            currency: _s(m['currency']).isEmpty ? 'TRY' : _s(m['currency'])),
    ].where((e) => e.isNotEmpty).join(' · '),
    (c, id) => c.goOrderDetail(id),
  ),
  _Group(
    (l) => l.coreSearchGroupProducts,
    Icons.inventory_2_outlined,
    '/products',
    (m) => _s(m['name']),
    (m) => _s(m['sku']),
    (c, id) => c.goProductDetail(id),
  ),
  _Group(
    (l) => l.coreSearchGroupPayments,
    Icons.account_balance_wallet_outlined,
    '/payments',
    (m) => _s(m['code']).isEmpty
        ? l10nCurrent.coreSearchPaymentFallback
        : _s(m['code']),
    (m) => [
      _s(m['customer_name']),
      if (m['amount'] != null)
        money(m['amount'],
            currency: _s(m['currency']).isEmpty ? 'TRY' : _s(m['currency'])),
      dayText(m['date'] ?? m['created_at']),
    ].where((e) => e.isNotEmpty).join(' · '),
    (c, id) => c.goPaymentDetail(id),
  ),
];

class _GlobalSearchDialog extends StatefulWidget {
  const _GlobalSearchDialog({required this.outer});

  /// Dialogu acan (kabuk) context: dialog kapandiktan sonra gezinme bununla.
  final BuildContext outer;

  @override
  State<_GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends State<_GlobalSearchDialog> {
  final Dio _dio = sl<DioClient>().dio;
  final _q = TextEditingController();
  Timer? _debounce;
  int _seq = 0;
  bool _loading = false;
  String? _error;
  Map<_Group, List<Map<String, dynamic>>> _results = {};

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    final seq = ++_seq;
    if (q.length < 2) {
      setState(() {
        _results = {};
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final lists = await Future.wait(_groups.map((g) async {
        try {
          final r = await _dio
              .get(g.path, queryParameters: {'q': q, 'limit': 5, 'page': 1});
          final data = (r.data['data'] as List?) ?? const [];
          return data
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } on DioException catch (e) {
          // Yetkisi olmayan grup (403) sessizce bos kalir.
          if (e.response?.statusCode == 403) return <Map<String, dynamic>>[];
          rethrow;
        }
      }));
      if (!mounted || seq != _seq) return;
      UxMetrics.search(
          queryLength: q.length,
          results: lists.fold(0, (n, l) => n + l.length));
      setState(() {
        _results = {
          for (var i = 0; i < _groups.length; i++)
            if (lists[i].isNotEmpty) _groups[i]: lists[i],
        };
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = MediaQuery.sizeOf(context);
    final q = _q.text.trim();
    final l = context.l10n;
    Widget body;
    if (_error != null) {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!,
              textAlign: TextAlign.center, style: TextStyle(color: p.ink2)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: _search, child: Text(l.commonRetry)),
        ]),
      );
    } else if (q.length < 2) {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Text(l.coreSearchIntro,
            textAlign: TextAlign.center, style: TextStyle(color: p.ink3)),
      );
    } else if (!_loading && _results.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Text(l.coreSearchNoResults(q),
            textAlign: TextAlign.center, style: TextStyle(color: p.ink3)),
      );
    } else {
      body = ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          for (final e in _results.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Text(trUpper(e.key.title(l)),
                  style: context.type.caption.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: p.ink3)),
            ),
            for (final m in e.value)
              ListTile(
                leading: Icon(e.key.icon, color: p.primary),
                title: Text(e.key.titleOf(m),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: e.key.subOf(m).isEmpty
                    ? null
                    : Text(e.key.subOf(m),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  final id = _s(m['id']);
                  Navigator.of(context).pop();
                  if (widget.outer.mounted) e.key.open(widget.outer, id);
                },
              ),
          ],
        ],
      );
    }

    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding:
          EdgeInsets.fromLTRB(16, size.height < 700 ? 16 : 64, 16, 16),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: 640, maxHeight: size.height * 0.8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 4),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _q,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _onChanged,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l.coreSearchHint,
                  ),
                ),
              ),
              IconButton(
                tooltip: l.commonClose,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Flexible(child: body),
        ]),
      ),
    );
  }
}
