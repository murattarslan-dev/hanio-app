import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/form_values.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/location_picker.dart';
import '../../../../core/widgets/partner_picker.dart';
import '../../data/visit_repository.dart';
import '../../logic/visit_rules.dart';
import '../../../../l10n/l10n.dart';

/// Yeni ziyaret olusturma dialogu. Basariliysa Navigator.pop(context, true).
/// Musteri sunucuda aranir (PartnerPickerField; ilk 100 kayitla sinirli degil).
class VisitFormDialog extends StatefulWidget {
  const VisitFormDialog({super.key, this.repository});

  /// Testlerde sahte depo verilir; bos ise `VisitRepository()`.
  final VisitRepository? repository;

  @override
  State<VisitFormDialog> createState() => _VisitFormDialogState();
}

class _VisitFormDialogState extends State<VisitFormDialog> {
  late final VisitRepository _repo = widget.repository ?? VisitRepository();
  final _purpose = TextEditingController();
  final _notes = TextEditingController();

  String _type = 'unplanned';
  String? _customerId;
  String? _customerName;
  DateTime? _plannedAt;

  /// Planlanan baslangic/bitis saati (istege bagli; gunun saati).
  ({int h, int m})? _start;
  ({int h, int m})? _end;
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

  Future<void> _pickTime(bool end) async {
    final cur = end ? (_end ?? _start) : _start;
    final t = await showTimePicker(
      context: context,
      initialTime: cur == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: cur.h, minute: cur.m),
    );
    if (t == null) return;
    setState(() {
      final v = (h: t.hour, m: t.minute);
      if (end) {
        _end = v;
      } else {
        _start = v;
      }
      _dirty = true;
    });
  }

  String? get _timeError => switch (visitTimeIssue(_start, _end)) {
        VisitTimeIssue.endWithoutStart => context.l10n.visitsFormEndNeedsStart,
        VisitTimeIssue.endNotAfterStart =>
          context.l10n.visitsFormEndBeforeStart,
        null => null,
      };

  String _hm(({int h, int m}) t) =>
      '${t.h.toString().padLeft(2, '0')}:${t.m.toString().padLeft(2, '0')}';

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
    if (_type == 'planned' && _timeError != null) return;
    final plan = _type == 'planned' && _plannedAt != null
        ? visitPlanBody(_plannedAt!, _start, _end)
        : null;
    final body = <String, dynamic>{
      'type': _type,
      'customer_id': _customerId,
      if (_lat != null) 'check_in_lat': _lat,
      if (_lng != null) 'check_in_lng': _lng,
      if (plan != null) 'planned_at': plan.plannedAt,
      if (plan?.plannedEndAt != null) 'planned_end_at': plan!.plannedEndAt,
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

  /// Istege bagli saat alani; secilince temizle dugmesi cikar.
  Widget _timeField(String label, ({int h, int m})? v, bool end) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _pickTime(end),
      child: InputDecorator(
        isEmpty: v == null,
        decoration: InputDecoration(
          labelText: label,
          hintText: context.l10n.visitsFormTimeOptional,
          suffixIcon: v == null
              ? const Icon(Icons.schedule, size: 18)
              : IconButton(
                  tooltip: context.l10n.visitsFormClearTime,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() {
                    if (end) {
                      _end = null;
                    } else {
                      _start = null;
                    }
                    _dirty = true;
                  }),
                ),
        ),
        child: v == null ? null : Text(_hm(v)),
      ),
    );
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
                  const SizedBox(height: 12),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: _timeField(
                            context.l10n.visitsFormStartTime, _start, false)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: _timeField(
                            context.l10n.visitsFormEndTime, _end, true)),
                  ]),
                  if (_timeError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 4),
                      child: Text(_timeError!,
                          key: const ValueKey('visit-time-error'),
                          style:
                              context.type.caption.copyWith(color: p.danger)),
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
