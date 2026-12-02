import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../l10n/l10n.dart';
import '../documents_module.dart';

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
  String? _loadError;
  final _formKey = GlobalKey<FormState>();
  String? _initialSig;
  bool _saved = false;

  String _sig() => '${_name.text}\u0000${_body.text}\u0000$_active';
  bool get _dirty => !_saved && _initialSig != null && _sig() != _initialSig;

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
    if (_loadError != null) {
      setState(() {
        _loadError = null;
        _loading = true;
      });
    }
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
        _initialSig = _sig();
      });
    } catch (e) {
      // Duzenlenen sozlesme yuklenemezse bos form acilmaz (ustune yazar).
      if (mounted) setState(() => _loadError = apiErrorMessage(e));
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
    setState(() {});
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? true)) {
      return _snack(context.l10n.documentsFormMissingFields);
    }
    setState(() => _saving = true);
    try {
      await _repo.save(
          id: widget.id,
          name: _name.text.trim(),
          body: _body.text.trim(),
          active: _active);
      if (!mounted) return;
      setState(() => _saved = true);
      _snack(context.l10n.documentsContractSaved);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        context.goContracts();
      }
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
      hintStyle: context.type.body.copyWith(color: p.ink3),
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
    final l = context.l10n;
    if (_loading) {
      return const Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      return Scaffold(
          backgroundColor: Colors.transparent,
          body: Padding(
              padding: const EdgeInsets.all(24),
              child: HanioError(message: _loadError, onRetry: _load)));
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: UnsavedChangesGuard(
        dirty: _dirty,
        child: Form(
          key: _formKey,
          child: Column(children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      Text(l.documentsContractNameLabel, style: _cap(p)),
                      const SizedBox(height: 6),
                      TextFormField(
                          controller: _name,
                          textInputAction: TextInputAction.next,
                          validator: (v) => requiredText(v,
                              message: l.documentsContractNameRequired),
                          onChanged: (_) => setState(() {}),
                          decoration: _dec(l.documentsContractNameHint)),
                      const SizedBox(height: 18),
                      Text(l.documentsContractBodyLabel, style: _cap(p)),
                      const SizedBox(height: 4),
                      Text(l.documentsContractBodyHelp,
                          style: context.type.caption),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final f in _fields)
                          ActionChip(
                            backgroundColor: p.primaryTint,
                            side: BorderSide.none,
                            label: Text((f['label'] ?? f['key']).toString(),
                                style: context.type.caption.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: p.primaryInk)),
                            onPressed: () => _insert('${f['key']}'),
                          ),
                      ]),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _body,
                        minLines: 14,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        validator: (v) => requiredText(v,
                            message: l.documentsContractBodyRequired),
                        onChanged: (_) => setState(() {}),
                        style: context.type.body.copyWith(height: 1.5),
                        decoration: _dec(l.documentsContractBodyHint),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.line),
                        ),
                        child: Material(
                            type: MaterialType.transparency,
                            child: SwitchListTile(
                              value: _active,
                              onChanged: (v) => setState(() => _active = v),
                              title: Text(l.documentsContractActive,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: p.onSurface)),
                              subtitle: Text(l.documentsContractActiveHelp,
                                  style: context.type.caption),
                            )),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Kaydet uzun metnin sonunda kaybolmasin: sabit alt cubuk.
            HanioBottomBar(
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(
                    onPressed: _saving
                        ? null
                        : () => UnsavedChangesGuard.leave(context,
                            fallback: () => context.goContracts()),
                    child: Text(l.commonCancelForm)),
                const SizedBox(width: 8),
                HanioButton(l.commonSave,
                    icon: Icons.check, loading: _saving, onPressed: _save),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  TextStyle _cap(AppPalette p) => context.type.caption
      .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6);
}
