import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/bundle_pricing.dart';
import '../../data/bundle_repository.dart';
import '../../../../l10n/l10n.dart';

/// Pakete kategori bileseni ("50 Abutment") eklemek icin kategori secer.
/// Donus: secilen kategoriler [categoryProduct] haritasi olarak; iptalde null.
/// [existing]: pakette zaten olan kategori adlari (tekrar secilemez).
Future<List<Map<String, dynamic>>?> showCategoryPicker(BuildContext context,
    {Set<String> existing = const {}}) {
  return showModalBottomSheet<List<Map<String, dynamic>>>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
        heightFactor: .7, child: _CategoryPicker(existing: existing)),
  );
}

class _CategoryPicker extends StatefulWidget {
  const _CategoryPicker({required this.existing});
  final Set<String> existing;

  @override
  State<_CategoryPicker> createState() => _CategoryPickerState();
}

class _CategoryPickerState extends State<_CategoryPicker> {
  final _repo = BundleRepository();
  List<Map<String, dynamic>> _cats = const [];
  final _selected = <String>{};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (_error != null) {
      setState(() {
        _error = null;
        _loading = true;
      });
    }
    _repo.categories().then((c) {
      if (!mounted) return;
      setState(() {
        _cats = c;
        _loading = false;
      });
    }).catchError((Object e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    });
  }

  void _done() => Navigator.pop(context, [
        for (final c in _cats)
          if (_selected.contains('${c['name']}'))
            categoryProduct('${c['name']}', c),
      ]);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Text(context.l10n.bundlesCategoryPickerTitle,
            style: context.type.subtitle),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Text(
          context.l10n.bundlesCategoryPickerHint,
          style: context.type.caption,
        ),
      ),
      Expanded(child: _body(p)),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _selected.isEmpty ? null : _done,
            child: Text(_selected.isEmpty
                ? context.l10n.bundlesCategoryPickerSelect
                : context.l10n.bundlesCategoryPickerAdd(_selected.length)),
          ),
        ),
      ),
    ]);
  }

  Widget _body(AppPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return HanioError(message: _error, onRetry: _load);
    }
    if (_cats.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.l10n.bundlesCategoryPickerEmpty,
              textAlign: TextAlign.center, style: TextStyle(color: p.ink3)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      itemCount: _cats.length,
      separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
      itemBuilder: (_, i) {
        final c = _cats[i];
        final name = '${c['name']}';
        final taken = widget.existing.contains(name);
        final sel = _selected.contains(name);
        final count = (c['product_count'] as num?)?.toInt() ?? 0;
        return CheckboxListTile(
          value: taken || sel,
          onChanged: taken
              ? null
              : (v) => setState(() =>
                  v == true ? _selected.add(name) : _selected.remove(name)),
          activeColor: p.primary,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(name,
              style:
                  TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
          subtitle: Text(
            taken
                ? context.l10n.bundlesCategoryPickerTaken
                // avg_price API'de TRY karsiligidir.
                : context.l10n.bundlesCategoryPickerRow(
                    count,
                    money(parseNum(c['avg_price']) ?? 0, currency: 'TRY'),
                    '${c['unit'] ?? context.l10n.bundlesUnitFallback}'),
            style: context.type.caption,
          ),
        );
      },
    );
  }
}
