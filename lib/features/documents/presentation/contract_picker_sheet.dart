import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/contract_repository.dart';
import '../documents_module.dart' show DocumentRoutes;

/// Teklife eklenecek sozlesmeyi secer (yalniz aktifler). Donus: secilen sablon
/// ({id, name, ...}) ya da vazgecilirse null.
Future<Map<String, dynamic>?> showContractPicker(BuildContext context,
    {String? selectedId}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
        heightFactor: .7, child: _ContractPicker(selectedId: selectedId)),
  );
}

class _ContractPicker extends StatefulWidget {
  const _ContractPicker({this.selectedId});
  final String? selectedId;

  @override
  State<_ContractPicker> createState() => _ContractPickerState();
}

class _ContractPickerState extends State<_ContractPicker> {
  final _repo = ContractRepository();
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.list(activeOnly: true);
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Panel kapanir, yeni sozlesme formu acilir (form durumu korunur; kayittan
  /// sonra "Sözleşme ekle" ile yeniden secilir).
  void _create() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push<bool>(DocumentRoutes.newContract);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sözleşme ekle',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          const SizedBox(height: 4),
          Text('Seçilen sözleşme teklifle birlikte imzaya gönderilir.',
              style: TextStyle(fontSize: 12.5, color: p.ink3)),
        ]),
      ),
      Divider(height: 1, color: p.line),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: HanioError(message: _error, onRetry: _load))
                : _items.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: HanioEmptyState(
                          icon: Icons.description_outlined,
                          title: 'Aktif sözleşme yok',
                          subtitle:
                              'Satış ya da bakım sözleşmesini bir kez yaz, tekliflerde seç.',
                          action: FilledButton.icon(
                              onPressed: _create,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Sözleşme oluştur')),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 4),
                        itemBuilder: (_, i) {
                          final t = _items[i];
                          final selected = '${t['id']}' == widget.selectedId;
                          return ListTile(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            tileColor: selected ? p.primaryTint : null,
                            leading: Icon(Icons.description_outlined,
                                color: p.primaryInk),
                            title: Text((t['name'] ?? '').toString(),
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: p.onSurface)),
                            subtitle: Text(
                                (t['body'] ?? '')
                                    .toString()
                                    .replaceAll('\n', ' '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.ink3)),
                            trailing: selected
                                ? Icon(Icons.check_circle, color: p.primary)
                                : null,
                            onTap: () => Navigator.of(context).pop(t),
                          );
                        },
                      ),
      ),
    ]);
  }
}
