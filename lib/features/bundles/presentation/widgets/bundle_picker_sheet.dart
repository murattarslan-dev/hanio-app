import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/bundle_pricing.dart';
import '../../data/bundle_repository.dart';
import 'bundle_ui.dart';

/// Teklife eklenecek paketi secer (yalniz aktif paketler). Donus: secilen
/// paket (items[].product dahil API yaniti) ya da null.
Future<Map<String, dynamic>?> showBundlePicker(BuildContext context) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    // Kok navigator: kabugun alttaki yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) =>
        const FractionallySizedBox(heightFactor: .8, child: _BundlePicker()),
  );
}

class _BundlePicker extends StatefulWidget {
  const _BundlePicker();

  @override
  State<_BundlePicker> createState() => _BundlePickerState();
}

class _BundlePickerState extends State<_BundlePicker> {
  final _repo = BundleRepository();
  final _q = TextEditingController();
  List<Map<String, dynamic>> _items = const [];
  FxTable _fx = const FxTable.empty();
  bool _loading = true;
  String? _error;
  Timer? _debounce;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    // Kur alinamazsa fiyatlar cevrilmeden gosterilir; secici yine calisir.
    _repo.rates().then((fx) {
      if (mounted) setState(() => _fx = fx);
    }).catchError((Object _) {});
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.listPaged(q: q, active: true, limit: 50);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _loading = false;
      });
    } catch (e) {
      if (mounted && seq == _seq) {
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
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('Paket ekle',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          controller: _q,
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(
                const Duration(milliseconds: 300), () => _search(v.trim()));
          },
          decoration: const InputDecoration(
              isDense: true,
              hintText: 'Paket adı veya kodu',
              prefixIcon: Icon(Icons.search)),
        ),
      ),
      if (_loading)
        const LinearProgressIndicator(minHeight: 2)
      else
        const SizedBox(height: 2),
      Expanded(child: _list(p)),
    ]);
  }

  Widget _list(AppPalette p) {
    if (_error != null) {
      return HanioError(
          message: _error, onRetry: () => _search(_q.text.trim()));
    }
    if (!_loading && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _q.text.isEmpty
                ? 'Aktif paket yok. Paketler ekranından oluşturabilirsin.'
                : 'Sonuç bulunamadı',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.ink3),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final b = _items[i];
        final s = BundleSummary(b, _fx);
        return InkWell(
          onTap: () => Navigator.pop(context, b),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line),
            ),
            child: Row(children: [
              const BundleAvatar(size: 40),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((b['name'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: p.onSurface)),
                      const SizedBox(height: 2),
                      Text(
                        s.lines
                            .map((l) => '${qty(l.quantity)}× ${l.name}')
                            .join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.ink3),
                      ),
                    ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(money(s.price, currency: s.currency),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: p.onSurface)),
                const SizedBox(height: 3),
                SavingBadge(pct: s.savingPct),
              ]),
            ]),
          ),
        );
      },
    );
  }
}
