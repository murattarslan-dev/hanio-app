import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../data/contract_repository.dart';

/// Sozlesme sablonu ekle/duzenle. Alan cipleri imlecin oldugu yere {alan} ekler.
/// Silme yok: kullanilmayacak sablon pasife alinir (eski imzali belgeler etkilenmez).
class ContractEditorPage extends StatefulWidget {
  const ContractEditorPage({super.key, this.id});
  final String? id;

  @override
  State<ContractEditorPage> createState() => _ContractEditorPageState();
}

class _ContractEditorPageState extends State<ContractEditorPage> {
  final _repo = ContractRepository();
  final _name = TextEditingController();
  final _body = TextEditingController();
  List<Map<String, dynamic>> _fields = const [];
  bool _active = true;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final fields = await _repo.fields();
      Map<String, dynamic>? t;
      if (widget.id != null) t = await _repo.get(widget.id!);
      if (!mounted) return;
      setState(() {
        _fields = fields;
        if (t != null) {
          _name.text = (t['name'] ?? '').toString();
          _body.text = (t['body'] ?? '').toString();
          _active = t['is_active'] == true;
        }
      });
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _insert(String key) {
    final token = '{$key}';
    final sel = _body.selection;
    final text = _body.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    _body.value = TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return _snack('Sözleşme adı girin');
    if (_body.text.trim().isEmpty) return _snack('Sözleşme metni girin');
    setState(() => _saving = true);
    try {
      await _repo.save(
          id: widget.id,
          name: _name.text.trim(),
          body: _body.text.trim(),
          active: _active);
      if (!mounted) return;
      _snack('Sözleşme kaydedildi');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _dec(String hint) {
    final p = context.palette;
    OutlineInputBorder b(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c));
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: p.ink3, fontSize: 14),
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: b(p.line2),
      border: b(p.line2),
      focusedBorder: b(p.primary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return const Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
            children: [
              Text('SÖZLEŞME ADI', style: _cap(p)),
              const SizedBox(height: 6),
              TextField(
                  controller: _name, decoration: _dec('Örn. Satış Sözleşmesi')),
              const SizedBox(height: 18),
              Text('METİN', style: _cap(p)),
              const SizedBox(height: 4),
              Text(
                  'Alana dokunun, imlecin olduğu yere eklenir. Teklif imzaya gönderilirken doldurulur.',
                  style: TextStyle(fontSize: 12, color: p.ink3)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final f in _fields)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: p.primaryTint,
                    side: BorderSide.none,
                    label: Text((f['label'] ?? f['key']).toString(),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.primaryInk)),
                    onPressed: () => _insert('${f['key']}'),
                  ),
              ]),
              const SizedBox(height: 10),
              TextField(
                controller: _body,
                minLines: 14,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                style: TextStyle(fontSize: 14, height: 1.5, color: p.onSurface),
                decoration: _dec('Sözleşme maddelerini yazın...'),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.line),
                ),
                child: SwitchListTile(
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                  title: Text('Aktif',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: p.onSurface)),
                  subtitle: Text('Pasif sözleşme yeni tekliflerde seçilemez',
                      style: TextStyle(fontSize: 12, color: p.ink3)),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Kaydet',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _cap(AppPalette p) => TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.6,
      color: p.ink3);
}
