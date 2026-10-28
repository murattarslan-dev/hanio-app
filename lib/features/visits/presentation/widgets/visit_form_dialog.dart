import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/location_picker.dart';
import '../../data/visit_repository.dart';

/// Yeni ziyaret olusturma dialogu. Basariliysa Navigator.pop(context, true).
class VisitFormDialog extends StatefulWidget {
  const VisitFormDialog({super.key, required this.names});

  final Map<String, String> names; // customerId -> ad

  @override
  State<VisitFormDialog> createState() => _VisitFormDialogState();
}

class _VisitFormDialogState extends State<VisitFormDialog> {
  final _repo = VisitRepository();
  final _purpose = TextEditingController();
  final _notes = TextEditingController();

  String _type = 'unplanned';
  String? _customerId;
  DateTime? _plannedAt;
  double? _lat;
  double? _lng;
  bool _submitting = false;

  @override
  void dispose() {
    _purpose.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickPlanned() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _plannedAt ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _plannedAt = d);
  }

  Future<void> _submit() async {
    if (_customerId == null) return _snack('Müşteri seç');
    final body = <String, dynamic>{
      'type': _type,
      'customer_id': _customerId,
      if (_purpose.text.trim().isNotEmpty) 'purpose': _purpose.text.trim(),
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      if (_lat != null) 'check_in_lat': _lat,
      if (_lng != null) 'check_in_lng': _lng,
      if (_type == 'planned' && _plannedAt != null)
        'planned_at':
            '${_plannedAt!.toIso8601String().split('T').first}T00:00:00Z',
    };
    setState(() => _submitting = true);
    try {
      await _repo.create(body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Row(children: [
        Icon(Icons.location_on_outlined, color: Color(0xFFEA580C)),
        SizedBox(width: 10),
        Text('Yeni ziyaret'),
      ]),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'unplanned', label: Text('Plansız')),
                  ButtonSegment(value: 'planned', label: Text('Planlı')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _customerId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Müşteri'),
                items: [
                  for (final e in widget.names.entries)
                    DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value.isEmpty ? e.key : e.value)),
                ],
                onChanged: (v) => setState(() => _customerId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _purpose,
                decoration: const InputDecoration(labelText: 'Amaç'),
              ),
              if (_type == 'planned') ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickPlanned,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Planlanan tarih',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(_plannedAt == null
                        ? 'Seçilmedi'
                        : _plannedAt!.toIso8601String().split('T').first),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              LocationPickerField(
                label: 'Giriş konumu',
                lat: _lat,
                lng: _lng,
                onChanged: (lat, lng) => setState(() {
                  _lat = lat;
                  _lng = lng;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Not'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context, false),
            child: const Text('İptal')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
