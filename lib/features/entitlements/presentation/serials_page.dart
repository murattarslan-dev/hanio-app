import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../orders/orders_module.dart';
import '../../partners/partners_module.dart';
import '../data/entitlement_repository.dart';

/// Seri / lot takibi: bir seri ya da lot numarasinin hangi musteriye ve
/// hekime, hangi siparisle, ne zaman verildigini gosterir; UTS bildirim
/// durumu buradan isaretlenir. [customerId] verilirse o musteriyle sinirlidir.
class SerialsPage extends StatefulWidget {
  const SerialsPage({super.key, this.customerId});
  final String? customerId;

  @override
  State<SerialsPage> createState() => _SerialsPageState();
}

class _SerialsPageState extends State<SerialsPage> {
  static const _pageSize = 30;
  final _repo = EntitlementRepository();
  final _q = TextEditingController();
  Timer? _debounce;
  int _seq = 0;

  List<Map<String, dynamic>> _items = const [];
  int _total = 0, _page = 1;
  String? _uts; // null = tumu
  String? _customerId;
  bool _loading = true;
  bool _bulkBusy = false;
  String? _error;
  String? _customerName; // filtrelenen musterinin adi (kayitlardan)

  @override
  void initState() {
    super.initState();
    _customerId = widget.customerId;
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  /// [silent]: aksiyon sonrasi / asagi cekmede liste spinner'a donmez.
  Future<void> _load({bool silent = false}) async {
    final seq = ++_seq;
    if (!silent) setState(() => _loading = true);
    try {
      final r = await _repo.serials(
          q: _q.text,
          customerId: _customerId,
          utsStatus: _uts,
          page: _page,
          limit: _pageSize);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        if (_customerId != null) {
          for (final s in r.items) {
            final n = (s['customer_name'] ?? '').toString();
            if ('${s['customer_id']}' == _customerId && n.isNotEmpty) {
              _customerName = n;
              break;
            }
          }
        }
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  void _onQuery(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _page = 1;
      _load();
    });
  }

  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || !mounted) return;
    // GS1 DataMatrix: uzun kod yerine seri ya da parti numarasiyla aranir.
    final gs1 = parseGs1(code);
    _q.text = gs1?.serial ?? gs1?.lot ?? code.trim();
    _page = 1;
    _load();
  }

  bool get _filtered =>
      _q.text.trim().isNotEmpty || _uts != null || _customerId != null;

  void _clearFilters() {
    _q.clear();
    _uts = null;
    _customerId = null;
    _customerName = null;
    _page = 1;
    _load();
  }

  /// Gorunen sayfadaki tum "bekliyor" kayitlarini toplu isaretler: onayli,
  /// istek surerken kilitli.
  Future<void> _markAllNotified() async {
    if (_bulkBusy) return;
    final ids = [for (final s in _items) '${s['id']}'];
    if (!await confirmAction(context,
        title: '${ids.length} kayıt "ÜTS bildirildi" işaretlensin mi?',
        message:
            'Bu sayfada görünen ${ids.length} seri/lot kaydı ÜTS\'ye bildirilmiş sayılır. '
            'Yanlış işaretlenen kaydı satırdaki menüden "ÜTS bekliyor" yapabilirsin.',
        confirmLabel: 'Bildirildi işaretle',
        destructive: false)) {
      return;
    }
    if (!mounted) return;
    setState(() => _bulkBusy = true);
    await _setUts(ids, 'notified');
    if (mounted) setState(() => _bulkBusy = false);
  }

  Future<void> _setUts(List<String> ids, String status) async {
    try {
      await _repo.setUts(ids, status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${ids.length} kayıt: ${utsLabel(status)}')));
      await _load(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
            children: [
              Text('Seri / Lot Takibi',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              const SizedBox(height: 4),
              Text(
                  'Seri ya da lot numarasıyla hangi hekime, ne zaman verildiğini bulun; ÜTS bildirimlerini izleyin.',
                  style: TextStyle(fontSize: 12.5, color: p.ink3)),
              const SizedBox(height: 12),
              TextField(
                controller: _q,
                onChanged: _onQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Seri no / lot no ara',
                  suffixIcon: IconButton(
                      tooltip: 'Barkod okut',
                      icon: const Icon(Icons.qr_code_scanner),
                      onPressed: _scan),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final (v, l) in const [
                      (null, 'Tümü'),
                      ('pending', 'ÜTS bekliyor'),
                      ('notified', 'Bildirildi'),
                      ('not_required', 'Gerekmez')
                    ])
                      ChoiceChip(
                        label: Text(l),
                        selected: _uts == v,
                        onSelected: (_) {
                          _uts = v;
                          _page = 1;
                          _load();
                        },
                      ),
                    if (_customerId != null)
                      InputChip(
                        label: Text(_customerName ?? 'Bu müşteri'),
                        deleteButtonTooltipMessage: 'Müşteri filtresini kaldır',
                        onDeleted: () {
                          _customerId = null;
                          _customerName = null;
                          _page = 1;
                          _load();
                        },
                      ),
                  ]),
              if (_uts == 'pending' && _items.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _bulkBusy ? null : _markAllNotified,
                    icon: _bulkBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.done_all, size: 18),
                    label: Text(
                        'Görünen ${_items.length} kaydı "bildirildi" işaretle'),
                  ),
                ),
              const SizedBox(height: 8),
              if (_loading)
                const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                HanioError(message: _error, onRetry: _load)
              else if (_items.isEmpty)
                _filtered
                    ? HanioNoResults(onClear: _clearFilters)
                    : const HanioEmptyState(
                        icon: Icons.qr_code_2,
                        title: 'Henüz seri/lot kaydı yok',
                        subtitle:
                            'Seri ya da lot takipli ürün teslim edildikçe kayıtlar burada görünür.')
              else ...[
                for (final s in _items) _row(p, s),
                HanioPager(
                  page: _page,
                  pageSize: _pageSize,
                  total: _total,
                  noun: 'kayıt',
                  onPage: (v) {
                    _page = v;
                    _load();
                  },
                ),
              ],
            ]),
      ),
    );
  }

  Widget _row(AppPalette p, Map<String, dynamic> s) {
    final serial = (s['serial_no'] ?? '').toString();
    final lot = (s['lot_no'] ?? '').toString();
    final uts = (s['uts_status'] ?? 'pending').toString();
    final tone = switch (uts) {
      'notified' => HanioTone.teal,
      'not_required' => HanioTone.neutral,
      _ => HanioTone.amber,
    };
    final purchase = s['direction'] == 'purchase';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HanioCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(serial.isNotEmpty ? serial : 'Lot $lot',
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: p.onSurface)),
                    if (serial.isNotEmpty && lot.isNotEmpty)
                      Text('Lot $lot',
                          style: TextStyle(fontSize: 12, color: p.ink3)),
                    if (serial.isEmpty)
                      Text('×${qty(s['quantity'])}',
                          style: TextStyle(fontSize: 12.5, color: p.ink2)),
                    HanioChip(utsLabel(uts), tone: tone),
                    if (purchase)
                      const HanioChip('Alış', tone: HanioTone.neutral),
                  ]),
              const SizedBox(height: 3),
              Text(
                [
                  s['product_name'] ?? 'Ürün',
                  if ((s['product_sku'] ?? '').toString().isNotEmpty)
                    s['product_sku']
                ].join(' · '),
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600, color: p.ink2),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () => context.goPartnerDetail('${s['customer_id']}'),
                child: Text(
                  [
                    s['customer_name'] ?? '',
                    if ((s['contact_name'] ?? '').toString().isNotEmpty)
                      '${s['contact_name']}',
                  ].join(' · '),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.primary),
                ),
              ),
              Text(
                [
                  trDate(s['delivered_at']),
                  if ((s['expiry_date'] ?? '').toString().isNotEmpty)
                    'SKT ${trDate(s['expiry_date'])}',
                  if ((s['uts_notified_at'] ?? '').toString().isNotEmpty)
                    'Bildirim ${trDate(s['uts_notified_at'])}',
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: p.ink3),
              ),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: 'İşlemler',
            icon: Icon(Icons.more_vert, color: p.ink2),
            color: p.surface,
            onSelected: (v) => v == 'order'
                ? context.goOrderDetail('${s['order_id']}')
                : _setUts(['${s['id']}'], v),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'order', child: Text('Siparişi aç')),
              if (uts != 'notified')
                const PopupMenuItem(
                    value: 'notified', child: Text('ÜTS bildirildi')),
              if (uts != 'pending')
                const PopupMenuItem(
                    value: 'pending', child: Text('ÜTS bekliyor')),
              if (uts != 'not_required')
                const PopupMenuItem(
                    value: 'not_required', child: Text('ÜTS gerekmez')),
            ],
          ),
        ]),
      ),
    );
  }
}
