import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/category_field.dart';
import '../../data/payment_repository.dart';

/// Gider/gelir kategorilerini yonetme (owner): yeniden adlandirma ya da yazim
/// farkli iki kategoriyi birlestirme (POST /payments/categories/rename).
/// Bir degisiklik yapildiysa true.
Future<bool> showCategoryManager(BuildContext context,
    {required PaymentRepository repo, required String direction}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _CategoryManager(repo: repo, direction: direction),
  );
  return changed == true;
}

class _CategoryManager extends StatefulWidget {
  const _CategoryManager({required this.repo, required this.direction});
  final PaymentRepository repo;
  final String direction;

  @override
  State<_CategoryManager> createState() => _CategoryManagerState();
}

class _CategoryManagerState extends State<_CategoryManager> {
  List<String> _items = const [];
  bool _loading = true;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list =
          await widget.repo.paymentCategories(direction: widget.direction);
      if (mounted) {
        setState(() {
          _items = list;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = apiErrorMessage(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _rename(String from) async {
    final others = _items.where((c) => c != from).toList();
    final to = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(from: from, others: others),
    );
    if (to == null || to.trim().isEmpty || to.trim() == from || !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      final n = await widget.repo.renameCategory(
          from: from, to: to.trim(), direction: widget.direction);
      _changed = true;
      messenger.showSnackBar(SnackBar(
          content: Text('"$from" → "${to.trim()}" ($n kayıt güncellendi)')));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  widget.direction == 'in'
                      ? 'Gelir kategorileri'
                      : 'Gider kategorileri',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              const SizedBox(height: 4),
              Text(
                  'Yeniden adlandırın ya da yazımı farklı kategorileri birleştirin (ör. "Yakit" → "Yakıt"). Geçmiş kayıtlar da güncellenir.',
                  style: TextStyle(fontSize: 12.5, color: p.ink3)),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Text(_error!, style: TextStyle(color: p.danger))
              else if (_items.isEmpty)
                Text('Henüz kategori yok.',
                    style: TextStyle(fontSize: 13.5, color: p.ink3))
              else
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final c in _items)
                      ListTile(
                        key: ValueKey('category-$c'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(c,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: const Icon(Icons.edit_outlined, size: 20),
                        onTap: () => _rename(c),
                      ),
                  ]),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => Navigator.of(context).pop(_changed),
                    child: const Text('Kapat')),
              ),
            ]),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.from, required this.others});
  final String from;
  final List<String> others;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _c = TextEditingController(text: widget.from);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kategoriyi değiştir'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CategoryField(
            key: const ValueKey('category-rename'),
            controller: _c,
            categories: widget.others,
            decoration: const InputDecoration(
                labelText: 'Yeni ad',
                helperText: 'Var olan bir kategoriyi seçerseniz birleşir'),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç')),
        FilledButton(
            key: const ValueKey('category-rename-save'),
            onPressed: () => Navigator.pop(context, _c.text),
            child: const Text('Kaydet')),
      ],
    );
  }
}
