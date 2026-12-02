import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/form_values.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/location_picker.dart';
import '../../../../core/widgets/partner_picker.dart';
import '../../data/visit_repository.dart';
import '../../../../l10n/l10n.dart';

/// Yeni ziyaret olusturma dialogu. Basariliysa Navigator.pop(context, true).
/// Musteri sunucuda aranir (PartnerPickerField; ilk 100 kayitla sinirli degil).
class VisitFormDialog extends StatefulWidget {
  const VisitFormDialog({super.key});

  @override
  State<VisitFormDialog> createState() => _VisitFormDialogState();
}

class _VisitFormDialogState extends State<VisitFormDialog> {
  final _repo = VisitRepository();
  final _purpose = TextEditingController();
  final _notes = TextEditingController();

  String _type = 'unplanned';
  String? _customerId;
  String? _customerName;
  DateTime? _plannedAt;
  double? _lat;
  double? _lng;
  bool _submitting = false;
  bool _dirty = false;
  bool _showErrors = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _purpose.addListener(_markDirty);
    _notes.addListener(_markDirty);
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _purpose.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _pickPlanned() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _plannedAt ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() {
        _plannedAt = d;
        _dirty = true;
      });
    }
  }

  String? get _customerError => _showErrors && _customerId == null
      ? context.l10n.visitsFormCustomerRequired
      : null;
  String? get _plannedError =>
      _showErrors && _type == 'planned' && _plannedAt == null
          ? context.l10n.visitsFormPlannedDateRequired
          : null;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _showErrors = true);
    if (_customerError != null || _plannedError != null) return;
    final body = <String, dynamic>{
      'type': _type,
      'customer_id': _customerId,
      if (_lat != null) 'check_in_lat': _lat,
      if (_lng != null) 'check_in_lng': _lng,
      if (_type == 'planned' && _plannedAt != null)
        'planned_at':
            '${_plannedAt!.year.toString().padLeft(4, '0')}-${_plannedAt!.month.toString().padLeft(2, '0')}-${_plannedAt!.day.toString().padLeft(2, '0')}T00:00:00Z',
    };
    putText(body, 'purpose', _purpose.text, editing: false);
    putText(body, 'notes', _notes.text, editing: false);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _repo.create(body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !_dirty && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_submitting) _cancel();
      },
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(children: [
          Icon(Icons.location_on_outlined, color: p.accent),
          const SizedBox(width: 10),
          Text(context.l10n.visitsFormTitle),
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
                  segments: [
                    ButtonSegment(
                        value: 'unplanned',
                        label: Text(context.l10n.visitsTypeUnplanned)),
                    ButtonSegment(
                        value: 'planned',
                        label: Text(context.l10n.visitsTypePlanned)),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() {
                    _type = s.first;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: 16),
                Text(context.l10n.visitsFormCustomerLabel,
                    style: context.type.label),
                const SizedBox(height: 6),
                PartnerPickerField(
                  name: _customerName,
                  hint: context.l10n.visitsFormCustomerHint,
                  search: _repo.searchPartners,
                  onPicked: (m) => setState(() {
                    _customerId = (m['id'] ?? '').toString();
                    _customerName = (m['name'] ?? '').toString();
                    _dirty = true;
                  }),
                ),
                if (_customerError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(_customerError!,
                        style: context.type.caption.copyWith(color: p.danger)),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _purpose,
                  maxLength: 255,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                      labelText: context.l10n.visitsFieldPurpose,
                      counterText: ''),
                ),
                if (_type == 'planned') ...[
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickPlanned,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: context.l10n.visitsFormPlannedDateLabel,
                        errorText: _plannedError,
                        suffixIcon:
                            const Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(_plannedAt == null
                          ? context.l10n.visitsFormNotSelected
                          : dayText(_plannedAt)),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                LocationPickerField(
                  label: context.l10n.visitsCheckInLocation,
                  lat: _lat,
                  lng: _lng,
                  onChanged: (lat, lng) => setState(() {
                    _lat = lat;
                    _lng = lng;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  maxLength: 2000,
                  decoration: InputDecoration(
                      labelText: context.l10n.visitsFieldNote, counterText: ''),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: context.type.bodySm.copyWith(color: p.danger)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: _submitting ? null : _cancel,
              child: Text(context.l10n.commonCancelForm)),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(context.l10n.commonSave),
          ),
        ],
      ),
    );
  }
}
