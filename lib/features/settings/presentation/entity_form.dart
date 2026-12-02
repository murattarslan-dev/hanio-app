import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../data/settings_repository.dart';
import '../logic/profile_fields.dart';
import '../../../l10n/l10n.dart';

class FieldSpec {
  const FieldSpec(this.key, this.label,
      {this.multiline = false,
      this.date = false,
      this.options,
      this.optionLabels,
      this.keyboard,
      this.required = false,
      this.validator,
      this.maxLength,
      this.digitsOnly = false,
      this.autofill});
  final String key;
  final String label;
  final bool multiline;
  final bool date;
  final List<String>? options;

  /// Secenek degeri -> gorunen etiket (yoksa deger gosterilir).
  final Map<String, String>? optionLabels;
  final TextInputType? keyboard;
  final bool required;
  final FormFieldValidator<String>? validator;
  final int? maxLength;

  /// Yalniz rakam girilir (TC, vergi no, posta kodu).
  final bool digitsOnly;
  final String? autofill;
}

/// Resim + alanlar + opsiyonel alt bolum iceren genel form (profil / sirket).
/// Her zaman mevcut kaydi duzenler: bos birakilan alan `null` gider ki
/// kullanici bir degeri silebilsin (`putText` / `putValue`).
class EntityForm extends StatefulWidget {
  const EntityForm({
    super.key,
    required this.repo,
    required this.initial,
    required this.fields,
    required this.onSave,
    this.imageKey = '',
    this.imageFolder = 'misc',
    this.circleImage = true,
    this.footer,
    this.onDirtyChanged,
  });

  final SettingsRepository repo;
  final Map initial;
  final List<FieldSpec> fields;
  final String imageKey;
  final String imageFolder;
  final bool circleImage;
  final Widget? footer;
  final Future<String?> Function(Map<String, dynamic> body) onSave;

  /// Kaydedilmemis degisiklik durumu degisince (genis ekranda sekme gecisi
  /// onayi icin).
  final ValueChanged<bool>? onDirtyChanged;

  @override
  State<EntityForm> createState() => _EntityFormState();
}

class _EntityFormState extends State<EntityForm> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _selects = <String, String?>{};
  final _dates = <String, String?>{}; // API degeri YYYY-MM-DD
  String? _imageUrl;
  bool _uploading = false;
  bool _saving = false;
  bool _dirty = false;
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final v = widget.initial[f.key];
      if (f.options != null) {
        _selects[f.key] =
            (f.options!.contains(v?.toString())) ? v.toString() : null;
      } else if (f.date) {
        _dates[f.key] = dateOnlyValue(v);
      } else {
        _controllers[f.key] = TextEditingController(text: v?.toString() ?? '');
      }
    }
    if (widget.imageKey.isNotEmpty) {
      _imageUrl = (widget.initial[widget.imageKey] ?? '').toString();
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _markDirty([bool v = true]) {
    if (_dirty == v) return;
    setState(() => _dirty = v);
    widget.onDirtyChanged?.call(v);
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final url = await widget.repo.uploadImage(file, widget.imageFolder);
      if (mounted) {
        setState(() => _imageUrl = url);
        _markDirty();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickDate(FieldSpec f) async {
    final cur = DateTime.tryParse(_dates[f.key] ?? '');
    final d = await showDatePicker(
      context: context,
      initialDate: cur ?? DateTime(1990),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() => _dates[f.key] = dateOnlyValue(d.toIso8601String()));
      _markDirty();
    }
  }

  Future<void> _submit() async {
    if (_saving || _uploading) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsFormInvalid)));
      return;
    }
    final body = <String, dynamic>{};
    for (final f in widget.fields) {
      if (f.options != null) {
        putValue(body, f.key, _selects[f.key], editing: true);
      } else if (f.date) {
        // tarihler YYYY-MM-DD (date kolonu bunu kabul eder)
        putValue(body, f.key, _dates[f.key], editing: true);
      } else {
        // Zorunlu alan bos olamaz (validator); digerleri silinebilir.
        putText(body, f.key, _controllers[f.key]!.text, editing: true);
      }
    }
    if (widget.imageKey.isNotEmpty && (_imageUrl ?? '').isNotEmpty) {
      body[widget.imageKey] = _imageUrl;
    }
    setState(() => _saving = true);
    final err = await widget.onSave(body);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      _markDirty(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return UnsavedChangesGuard(
      dirty: _dirty,
      child: Form(
        key: _formKey,
        autovalidateMode: _autovalidate,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
          children: [
            if (widget.imageKey.isNotEmpty) _imagePicker(p),
            for (var i = 0; i < widget.fields.length; i++) ...[
              _field(widget.fields[i], last: i == widget.fields.length - 1),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _saving || _uploading ? null : _submit,
                child: _saving
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: p.onPrimary))
                    : Text(context.l10n.commonSave),
              ),
            ),
            if (widget.footer != null) ...[
              const SizedBox(height: 24),
              widget.footer!,
            ],
          ],
        ),
      ),
    );
  }

  Widget _imagePicker(AppPalette p) {
    final url = _imageUrl ?? '';
    final shape = widget.circleImage ? BoxShape.circle : BoxShape.rectangle;
    final radius = widget.circleImage ? null : BorderRadius.circular(14);
    return Center(
      child: Column(children: [
        Container(
          width: 96,
          height: 96,
          clipBehavior: Clip.antiAlias,
          // Beyaz zemin: logo/fotograf renkli zeminle cakismasin; gorsel yoksa ana renkte ikon.
          decoration: BoxDecoration(
            shape: shape,
            borderRadius: radius,
            color: Colors.white,
            border: Border.all(color: p.line2),
          ),
          child: _uploading
              ? const Center(child: CircularProgressIndicator())
              : (url.isEmpty
                  ? Icon(
                      widget.circleImage
                          ? Icons.person_outline
                          : Icons.business_outlined,
                      size: 40,
                      color: p.primary)
                  : Image.network(url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.broken_image_outlined, color: p.primary))),
        ),
        TextButton.icon(
          onPressed: _uploading ? null : _pickImage,
          icon: const Icon(Icons.add_a_photo_outlined, size: 18),
          label: Text(url.isEmpty
              ? context.l10n.settingsImageAdd
              : context.l10n.settingsImageChange),
        ),
        const SizedBox(height: 8),
      ]),
    );
  }

  Widget _field(FieldSpec f, {required bool last}) {
    if (f.options != null) {
      return DropdownButtonFormField<String?>(
        initialValue: _selects[f.key],
        decoration: InputDecoration(
            labelText: f.label, border: const OutlineInputBorder()),
        items: [
          // Secimi kaldirmak icin bos secenek.
          DropdownMenuItem<String?>(
              value: null, child: Text(context.l10n.settingsNotSpecified)),
          for (final o in f.options!)
            DropdownMenuItem<String?>(
                value: o, child: Text(f.optionLabels?[o] ?? o)),
        ],
        onChanged: (v) {
          setState(() => _selects[f.key] = v);
          _markDirty();
        },
      );
    }
    if (f.date) {
      final v = _dates[f.key];
      return Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => _pickDate(f),
          child: InputDecorator(
            isEmpty: v == null,
            decoration: InputDecoration(
              labelText: f.label,
              border: const OutlineInputBorder(),
              suffixIcon: v == null
                  ? const Icon(Icons.calendar_today_outlined, size: 18)
                  : IconButton(
                      tooltip: context.l10n.settingsClearDate,
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        setState(() => _dates[f.key] = null);
                        _markDirty();
                      },
                    ),
            ),
            child: Text(v == null ? '' : dayText(v)),
          ),
        ),
      );
    }
    return TextFormField(
      controller: _controllers[f.key],
      keyboardType: f.multiline
          ? TextInputType.multiline
          : (f.digitsOnly ? TextInputType.number : f.keyboard),
      textInputAction: f.multiline
          ? TextInputAction.newline
          : (last ? TextInputAction.done : TextInputAction.next),
      maxLines: f.multiline ? 3 : 1,
      maxLength: f.maxLength,
      autofillHints: f.autofill == null ? null : [f.autofill!],
      inputFormatters:
          f.digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
      onChanged: (_) => _markDirty(),
      decoration: InputDecoration(
          labelText: f.required ? '${f.label} *' : f.label,
          counterText: '',
          border: const OutlineInputBorder()),
      validator: (v) {
        if (f.required) {
          final r = requiredText(v,
              message: context.l10n.settingsFieldRequired(f.label));
          if (r != null) return r;
        }
        return f.validator?.call(v);
      },
    );
  }
}
