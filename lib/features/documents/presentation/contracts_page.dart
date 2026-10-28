import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../documents_module.dart';

/// Sirketin sozlesme sablonlari. Teklif formunda "Sozlesme ekle" ile bunlardan
/// biri secilir; metin teklif imzaya gonderilirken doldurulup dondurulur.
class ContractsPage extends StatefulWidget {
  const ContractsPage({super.key});

  @override
  State<ContractsPage> createState() => _ContractsPageState();
}

class _ContractsPageState extends State<ContractsPage> {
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
      final r = await _repo.list();
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open([String? id]) async {
    final changed = await (id == null
        ? context.pushNewContract()
        : context.pushContract(id));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          onPressed: () => _open(),
          icon: const Icon(Icons.add),
          label: const Text('Yeni sözleşme',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
              children: [
                Text(
                  'Tekliflere eklenecek sözleşme metinleri. {partner_adi} gibi alanlar teklif '
                  'imzaya gönderilirken otomatik doldurulur.',
                  style: TextStyle(fontSize: 12.5, color: p.ink3, height: 1.4),
                ),
                const SizedBox(height: 14),
                if (_loading && _items.isEmpty)
                  const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()))
                else if (_error != null)
                  Text(_error!, style: TextStyle(color: p.danger))
                else if (_items.isEmpty)
                  _empty(p)
                else
                  for (final t in _items) ...[
                    _tile(p, t),
                    const SizedBox(height: 10)
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(AppPalette p) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line),
        ),
        child: Column(children: [
          Icon(Icons.description_outlined, size: 34, color: p.ink3),
          const SizedBox(height: 10),
          Text('Henüz sözleşme yok',
              style:
                  TextStyle(fontWeight: FontWeight.w800, color: p.onSurface)),
          const SizedBox(height: 4),
          Text(
              'Satış sözleşmesi, bakım sözleşmesi gibi metinleri bir kez yazın; tekliflerde seçin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: p.ink3)),
        ]),
      );

  Widget _tile(AppPalette p, Map<String, dynamic> t) {
    final active = t['is_active'] == true;
    final body = (t['body'] ?? '').toString().replaceAll('\n', ' ');
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open('${t['id']}'),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
          ),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: p.primaryTint,
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.description_outlined,
                  size: 20, color: p.primaryInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text((t['name'] ?? '').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: p.onSurface)),
                      ),
                      if (!active) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: p.surfaceAlt,
                              borderRadius: BorderRadius.circular(999)),
                          child: Text('Pasif',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: p.ink3)),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    Text(body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: p.ink3)),
                  ]),
            ),
            Icon(Icons.chevron_right, color: p.ink3),
          ]),
        ),
      ),
    );
  }
}
