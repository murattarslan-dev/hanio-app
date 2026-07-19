import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/location_picker.dart';
import '../../logic/list_cubit.dart';
import '../../model/field_def.dart';
import '../../model/module_config.dart';

double? _toDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

typedef SaveFn = Future<String?> Function(Map<String, dynamic> body);
typedef DeleteFn = Future<String?> Function();

/// Liste ekraninda bir ogeyi (yeni/duzenle) acmak icin kisayol.
void openItemForm(
  BuildContext context,
  ModuleConfig config,
  CrudCubit cubit, {
  Map<String, dynamic>? item,
}) {
  openCrudForm(
    context,
    config: config,
    initial: item,
    onSave: (b) => cubit.save(b, id: item?['id'] as String?),
    onDelete: item == null ? null : () => cubit.remove(item['id'] as String),
  );
}

/// Formu genis ekranda dialog, dar ekranda tam sayfa olarak acar.
Future<void> openCrudForm(
  BuildContext context, {
  required ModuleConfig config,
  Map<String, dynamic>? initial,
  required SaveFn onSave,
  DeleteFn? onDelete,
}) {
  final view = CrudFormView(
    config: config,
    initial: initial,
    onSave: onSave,
    onDelete: onDelete,
  );
  if (isWide(context)) {
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final w = MediaQuery.of(dialogCtx).size.width;
        return Dialog(
          child: SizedBox(width: w < 520 ? w - 48 : 460, child: view),
        );
      },
    );
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(_titleFor(config, initial))),
        body: view,
      ),
    ),
  );
}

String _titleFor(ModuleConfig c, Map? initial) {
  if (!c.canWrite) return c.title;
  return initial == null ? 'Yeni kayit' : 'Duzenle';
}

class CrudFormView extends StatefulWidget {
  const CrudFormView({
    super.key,
    required this.config,
    required this.onSave,
    this.initial,
    this.onDelete,
  });

  final ModuleConfig config;
  final Map<String, dynamic>? initial;
  final SaveFn onSave;
  final DeleteFn? onDelete;

  @override
  State<CrudFormView> createState() => _CrudFormViewState();
}

class _CrudFormViewState extends State<CrudFormView> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _selects = <String, String?>{};
  final _toggles = <String, bool>{};
  final _locLat = <String, double?>{};
  final _locLng = <String, double?>{};
  bool _submitting = false;

  bool get _readOnly => !widget.config.canWrite;

  @override
  void initState() {
    super.initState();
    for (final f in widget.config.fields) {
      final v = widget.initial?[f.key];
      switch (f.type) {
        case FieldType.select:
          _selects[f.key] = (f.options?.contains(v?.toString()) ?? false) ? v.toString() : null;
        case FieldType.toggle:
          _toggles[f.key] = (v ?? f.defaultBool) == true;
        case FieldType.location:
          _locLat[f.key] = _toDouble(widget.initial?[f.latKey]);
          _locLng[f.key] = _toDouble(widget.initial?[f.lngKey]);
        case FieldType.date:
          // ISO/tarih stringinin ilk 10 karakteri (YYYY-MM-DD).
          final s = v?.toString() ?? '';
          _controllers[f.key] = TextEditingController(text: s.length >= 10 ? s.substring(0, 10) : '');
        case FieldType.number:
          _controllers[f.key] = TextEditingController(text: numToInput(v));
        default:
          _controllers[f.key] = TextEditingController(text: v?.toString() ?? '');
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isWide(context)) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(_titleFor(widget.config, widget.initial),
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            for (final f in widget.config.fields) ...[
              _buildField(f),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                if (widget.onDelete != null)
                  TextButton.icon(
                    onPressed: _submitting ? null : _delete,
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    label: const Text('Sil', style: TextStyle(color: Colors.red)),
                  ),
                const Spacer(),
                if (!isWide(context) || widget.config.canWrite)
                  TextButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                    child: const Text('Kapat'),
                  ),
                if (widget.config.canWrite) ...[
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Kaydet'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(FieldDef f) {
    switch (f.type) {
      case FieldType.select:
        return DropdownButtonFormField<String>(
          value: _selects[f.key],
          decoration: InputDecoration(labelText: f.label),
          items: [
            for (final o in f.options ?? const [])
              DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: _readOnly ? null : (v) => setState(() => _selects[f.key] = v),
          validator: (v) => (f.required && (v == null || v.isEmpty)) ? 'Zorunlu' : null,
        );
      case FieldType.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          value: _toggles[f.key] ?? false,
          onChanged: _readOnly ? null : (v) => setState(() => _toggles[f.key] = v),
        );
      case FieldType.location:
        return LocationPickerField(
          label: f.label,
          lat: _locLat[f.key],
          lng: _locLng[f.key],
          enabled: !_readOnly,
          onChanged: (lat, lng) => setState(() {
            _locLat[f.key] = lat;
            _locLng[f.key] = lng;
          }),
        );
      case FieldType.date:
        return TextFormField(
          controller: _controllers[f.key],
          readOnly: true,
          decoration: InputDecoration(
            labelText: f.label,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          ),
          onTap: _readOnly ? null : () => _pickDate(f),
          validator: (v) =>
              (f.required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
        );
      default:
        return TextFormField(
          controller: _controllers[f.key],
          readOnly: _readOnly,
          keyboardType: switch (f.type) {
            FieldType.number => const TextInputType.numberWithOptions(decimal: true),
            FieldType.email => TextInputType.emailAddress,
            FieldType.phone => TextInputType.phone,
            FieldType.multiline => TextInputType.multiline,
            _ => TextInputType.text,
          },
          inputFormatters: f.type == FieldType.number ? [ThousandsInputFormatter()] : null,
          maxLines: f.type == FieldType.multiline ? 4 : 1,
          decoration: InputDecoration(labelText: f.label),
          validator: (v) =>
              (f.required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
        );
    }
  }

  Future<void> _pickDate(FieldDef f) async {
    final current = DateTime.tryParse(_controllers[f.key]!.text.trim());
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      final s = '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
      setState(() => _controllers[f.key]!.text = s);
    }
  }

  Map<String, dynamic> _collect() {
    final body = <String, dynamic>{};
    for (final f in widget.config.fields) {
      switch (f.type) {
        case FieldType.select:
          if (_selects[f.key] != null) body[f.key] = _selects[f.key];
        case FieldType.toggle:
          body[f.key] = _toggles[f.key] ?? false;
        case FieldType.number:
          final t = unformatInput(_controllers[f.key]!.text);
          if (t.isNotEmpty) {
            final d = double.tryParse(t) ?? 0;
            // Tam sayilari int gonder (backend int kolonlari 30.0'i reddeder).
            body[f.key] = d == d.roundToDouble() ? d.toInt() : d;
          }
        case FieldType.location:
          // Konum her zaman gonderilir (temizlenmisse null -> kolon bosaltilir).
          body[f.latKey] = _locLat[f.key];
          body[f.lngKey] = _locLng[f.key];
        case FieldType.date:
          final t = _controllers[f.key]!.text.trim();
          // Backend time.Time icin RFC3339 (YYYY-MM-DDT00:00:00Z).
          body[f.key] = t.isEmpty ? null : '${t}T00:00:00Z';
        default:
          final t = _controllers[f.key]!.text.trim();
          if (t.isNotEmpty) body[f.key] = t;
      }
    }
    return body;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final err = await widget.onSave(_collect());
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu kayit kalici olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _submitting = true);
    final err = await widget.onDelete!.call();
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }
}
