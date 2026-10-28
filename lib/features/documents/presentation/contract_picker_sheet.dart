import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../data/contract_repository.dart';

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
    _repo.list(activeOnly: true).then((r) {
      if (mounted) setState(() => _items = r);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    }).whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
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
            : _items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error ??
                            'Aktif sözleşme yok. Ayarlar → Belgeler → Sözleşmeler bölümünden ekleyin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.ink3),
                      ),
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
                            (t['body'] ?? '').toString().replaceAll('\n', ' '),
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
