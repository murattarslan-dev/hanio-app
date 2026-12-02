import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../network/api_error.dart';
import '../theme/app_theme.dart';

/// Arama fonksiyonu: ada gore sunucuda arar (bos sorgu = son eklenenler).
typedef PartnerSearch = Future<List<Map<String, dynamic>>> Function(String q);

/// Secili partneri gosteren alan; dokununca aramali secici acilir. Liste
/// sunucuda aranir, ilk 100 kayitla sinirli degildir.
class PartnerPickerField extends StatelessWidget {
  const PartnerPickerField({
    super.key,
    required this.name,
    required this.search,
    required this.onPicked,
    this.hint,
    this.title,
  });

  /// Secili partnerin adi (null = secilmedi).
  final String? name;
  final PartnerSearch search;
  final ValueChanged<Map<String, dynamic>> onPicked;

  /// Bos ise "Seçin…".
  final String? hint;

  /// Bos ise "Müşteri seç".
  final String? title;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked =
            await showPartnerPicker(context, search: search, title: title);
        if (picked != null) onPicked(picked);
      },
      child: InputDecorator(
        decoration: const InputDecoration(isDense: true),
        child: Row(children: [
          Expanded(
            child: Text(
              name ?? hint ?? context.l10n.corePickerHint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.body
                  .copyWith(color: name == null ? p.ink3 : p.onSurface),
            ),
          ),
          Icon(Icons.search, size: 20, color: p.ink3),
        ]),
      ),
    );
  }
}

/// Aramali partner secici (alt panel). Donus: secilen partner ya da null.
Future<Map<String, dynamic>?> showPartnerPicker(BuildContext context,
    {required PartnerSearch search, String? title}) {
  final t = title ?? context.l10n.corePartnerPickerTitle;
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    // Kok navigator: kabugun yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
        heightFactor: .85, child: _PartnerPicker(search: search, title: t)),
  );
}

class _PartnerPicker extends StatefulWidget {
  const _PartnerPicker({required this.search, required this.title});
  final PartnerSearch search;
  final String title;

  @override
  State<_PartnerPicker> createState() => _PartnerPickerState();
}

class _PartnerPickerState extends State<_PartnerPicker> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;
  int _req = 0;

  @override
  void initState() {
    super.initState();
    _run('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _run(String q) async {
    final my = ++_req;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.search(q);
      if (!mounted || my != _req) return;
      setState(() {
        _items = r;
        _loading = false;
      });
    } catch (e) {
      if (mounted && my == _req) {
        setState(() {
          _loading = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(v));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.title,
            style: context.type.subtitle
                .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('partner-search'),
          controller: _q,
          autofocus: true,
          decoration: InputDecoration(
              hintText: context.l10n.corePartnerPickerSearchHint,
              prefixIcon: const Icon(Icons.search),
              isDense: true),
          onChanged: _onChanged,
        ),
        const SizedBox(height: 8),
        if (_loading) const LinearProgressIndicator(),
        Expanded(
          child: _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: p.danger)))
              : !_loading && _items.isEmpty
                  ? Center(
                      child: Text(context.l10n.commonNoResults,
                          style: TextStyle(color: p.ink3)))
                  : ListView.separated(
                      itemCount: _items.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: p.line),
                      itemBuilder: (_, i) {
                        final m = _items[i];
                        final sub = [m['city'], m['phone']]
                            .where((e) => '${e ?? ''}'.isNotEmpty)
                            .join(' · ');
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${m['name'] ?? ''}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: sub.isEmpty ? null : Text(sub),
                          onTap: () => Navigator.of(context).pop(m),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
