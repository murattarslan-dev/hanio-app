import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../data/settings_repository.dart';

class FieldSpec {
  const FieldSpec(this.key, this.label,
      {this.multiline = false,
      this.date = false,
      this.options,
      this.keyboard,
      this.required = false});
  final String key;
  final String label;
  final bool multiline;
  final bool date;
  final List<String>? options;
  final TextInputType? keyboard;
  final bool required;
}

/// Resim + alanlar + opsiyonel alt bolum iceren genel form.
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
  });

  final SettingsRepository repo;
  final Map initial;
  final List<FieldSpec> fields;
  final String imageKey;
  final String imageFolder;
  final bool circleImage;
  final Widget? footer;
  final Future<String?> Function(Map<String, dynamic> body) onSave;

  @override
  State<EntityForm> createState() => _EntityFormState();
}

class _EntityFormState extends State<EntityForm> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _selects = <String, String?>{};
  String? _imageUrl;
  bool _uploading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final v = widget.initial[f.key];
      if (f.options != null) {
        _selects[f.key] =
            (f.options!.contains(v?.toString())) ? v.toString() : null;
      } else {
        final s = v?.toString() ?? '';
        _controllers[f.key] = TextEditingController(
            text: f.date && s.length >= 10 ? s.substring(0, 10) : s);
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

  Future<void> _pickImage() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final url = await widget.repo.uploadImage(file, widget.imageFolder);
      if (mounted) setState(() => _imageUrl = url);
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
    final cur = DateTime.tryParse(_controllers[f.key]!.text.trim());
    final d = await showDatePicker(
      context: context,
      initialDate: cur ?? DateTime(1990),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() => _controllers[f.key]!.text =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final body = <String, dynamic>{};
    for (final f in widget.fields) {
      if (f.options != null) {
        if (_selects[f.key] != null) body[f.key] = _selects[f.key];
      } else {
        final t = _controllers[f.key]!.text.trim();
        if (t.isEmpty) continue;
        body[f.key] = t; // tarihler YYYY-MM-DD (date kolonu bunu kabul eder)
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.imageKey.isNotEmpty) _imagePicker(scheme),
          for (final f in widget.fields) ...[
            _field(f),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kaydet'),
            ),
          ),
          if (widget.footer != null) ...[
            const SizedBox(height: 24),
            widget.footer!,
          ],
        ],
      ),
    );
  }

  Widget _imagePicker(ColorScheme scheme) {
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
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: _uploading
              ? const Center(child: CircularProgressIndicator())
              : (url.isEmpty
                  ? Icon(
                      widget.circleImage
                          ? Icons.person_outline
                          : Icons.business_outlined,
                      size: 40,
                      color: scheme.primary)
                  : Image.network(url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                          Icons.broken_image_outlined,
                          color: scheme.primary))),
        ),
        TextButton.icon(
          onPressed: _uploading ? null : _pickImage,
          icon: const Icon(Icons.add_a_photo_outlined, size: 18),
          label: Text(url.isEmpty ? 'Görsel ekle' : 'Değiştir'),
        ),
        const SizedBox(height: 8),
      ]),
    );
  }

  Widget _field(FieldSpec f) {
    if (f.options != null) {
      return DropdownButtonFormField<String>(
        initialValue: _selects[f.key],
        decoration: InputDecoration(
            labelText: f.label, border: const OutlineInputBorder()),
        items: [
          for (final o in f.options!) DropdownMenuItem(value: o, child: Text(o))
        ],
        onChanged: (v) => setState(() => _selects[f.key] = v),
      );
    }
    if (f.date) {
      return TextFormField(
        controller: _controllers[f.key],
        readOnly: true,
        decoration: InputDecoration(
            labelText: f.label,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18)),
        onTap: () => _pickDate(f),
      );
    }
    return TextFormField(
      controller: _controllers[f.key],
      keyboardType: f.multiline ? TextInputType.multiline : f.keyboard,
      maxLines: f.multiline ? 3 : 1,
      decoration: InputDecoration(
          labelText: f.label, border: const OutlineInputBorder()),
      validator: (v) =>
          (f.required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
    );
  }
}
