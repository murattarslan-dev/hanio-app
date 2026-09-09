import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/location_picker.dart';
import '../../logic/list_cubit.dart';
import '../../model/field_def.dart';
import '../../model/module_config.dart';

const _brand = Color(0xFF0F766E);
const _red = Color(0xFFDC2626);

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

/// Formu genis ekranda ortalanmis kart-dialog, dar ekranda tam sayfa olarak acar.
Future<void> openCrudForm(
  BuildContext context, {
  required ModuleConfig config,
  Map<String, dynamic>? initial,
  required SaveFn onSave,
  DeleteFn? onDelete,
}) {
  if (isWide(context)) {
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final size = MediaQuery.of(dialogCtx).size;
        final w = size.width < 640 ? size.width - 48 : 600.0;
        final h = size.height * 0.86;
        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: SizedBox(
            width: w,
            height: h,
            child: CrudFormView(config: config, initial: initial, onSave: onSave, onDelete: onDelete, showHeader: true),
          ),
        );
      },
    );
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(_titleFor(config, initial))),
        body: CrudFormView(config: config, initial: initial, onSave: onSave, onDelete: onDelete, showHeader: false),
      ),
    ),
  );
}

String _titleFor(ModuleConfig c, Map? initial) {
  if (!c.canWrite) return c.title;
  return initial == null ? 'Yeni kayıt' : 'Düzenle';
}

class CrudFormView extends StatefulWidget {
  const CrudFormView({
    super.key,
    required this.config,
    required this.onSave,
    this.initial,
    this.onDelete,
    this.showHeader = false,
  });

  final ModuleConfig config;
  final Map<String, dynamic>? initial;
  final SaveFn onSave;
  final DeleteFn? onDelete;
  final bool showHeader;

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

  /// Alanlari grup sirasini koruyarak grupla.
  List<MapEntry<String, List<FieldDef>>> get _groups {
    final order = <String>[];
    final map = <String, List<FieldDef>>{};
    for (final f in widget.config.fields) {
      final g = f.group ?? 'Genel';
      if (!map.containsKey(g)) {
        map[g] = [];
        order.add(g);
      }
      map[g]!.add(f);
    }
    return [for (final g in order) MapEntry(g, map[g]!)];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = _groups;
    final single = groups.length == 1 && groups.first.key == 'Genel';

    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (widget.showHeader)
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                Expanded(child: Text(_titleFor(widget.config, widget.initial), style: Theme.of(context).textTheme.titleLarge)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
              ]),
            ),
          Expanded(
            child: ListView(
              // Mobilde alttaki yüzen hub'ı geçmesi için ekstra boşluk.
              padding: EdgeInsets.fromLTRB(16, 16, 16, widget.showHeader ? 24 : 120),
              children: [
                for (final g in groups) Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _sectionCard(single ? null : g.key, g.value),
                ),
                // Mobilde aksiyonlar inline (sabit footer yerine — hub çakışmasın).
                if (!widget.showHeader) _inlineActions(context),
              ],
            ),
          ),
          if (widget.showHeader) _footer(context),
        ],
      ),
    );
  }

  Widget _inlineActions(BuildContext context) {
    return Row(children: [
      if (widget.onDelete != null)
        TextButton.icon(
          onPressed: _submitting ? null : _delete,
          icon: const Icon(Icons.delete_outline, color: _red, size: 20),
          label: const Text('Sil', style: TextStyle(color: _red)),
        ),
      const Spacer(),
      TextButton(onPressed: _submitting ? null : () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
      if (widget.config.canWrite) ...[
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    ]);
  }

  Widget _sectionCard(String? title, List<FieldDef> fields) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[
          Row(children: [
            Container(width: 3, height: 14, decoration: BoxDecoration(color: _brand, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Text(title.toUpperCase(), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: .4, color: scheme.outline)),
          ]),
          const SizedBox(height: 14),
        ],
        ..._fieldRows(fields),
      ]),
    );
  }

  List<Widget> _fieldRows(List<FieldDef> fields) {
    final wide = isWide(context);
    final rows = <Widget>[];
    for (var i = 0; i < fields.length; i++) {
      final f = fields[i];
      final pairable = wide && f.half && f.type != FieldType.location && f.type != FieldType.multiline;
      if (pairable && i + 1 < fields.length && fields[i + 1].half) {
        final next = fields[i + 1];
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _buildField(f)),
          const SizedBox(width: 12),
          Expanded(child: _buildField(next)),
        ]));
        i++;
      } else {
        rows.add(_buildField(f));
      }
      if (i < fields.length - 1) rows.add(const SizedBox(height: 14));
    }
    return rows;
  }

  Widget _footer(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            if (widget.onDelete != null)
              TextButton.icon(
                onPressed: _submitting ? null : _delete,
                icon: const Icon(Icons.delete_outline, color: _red, size: 20),
                label: const Text('Sil', style: TextStyle(color: _red)),
              ),
            const Spacer(),
            TextButton(
              onPressed: _submitting ? null : () => Navigator.of(context).pop(),
              child: const Text('Vazgeç'),
            ),
            if (widget.config.canWrite) ...[
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Kaydet'),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _buildField(FieldDef f) {
    switch (f.type) {
      case FieldType.select:
        return DropdownButtonFormField<String>(
          initialValue: _selects[f.key],
          isExpanded: true,
          decoration: InputDecoration(labelText: f.label),
          items: [
            for (final o in f.options ?? const [])
              DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: _readOnly ? null : (v) => setState(() => _selects[f.key] = v),
          validator: (v) => (f.required && (v == null || v.isEmpty)) ? 'Zorunlu' : null,
        );
      case FieldType.toggle:
        final scheme = Theme.of(context).colorScheme;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: Text(f.label, style: const TextStyle(fontSize: 14)),
            value: _toggles[f.key] ?? false,
            onChanged: _readOnly ? null : (v) => setState(() => _toggles[f.key] = v),
          ),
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
          validator: (v) => (f.required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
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
          validator: (v) => (f.required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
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
            body[f.key] = d == d.roundToDouble() ? d.toInt() : d;
          }
        case FieldType.location:
          body[f.latKey] = _locLat[f.key];
          body[f.lngKey] = _locLng[f.key];
        case FieldType.date:
          final t = _controllers[f.key]!.text.trim();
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
        content: const Text('Bu kayıt kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
