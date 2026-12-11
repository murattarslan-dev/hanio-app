import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../core/widgets/partner_picker.dart';
import '../../../../l10n/l10n.dart';
import '../../logic/activity_filter.dart';
import '../../logic/activity_labels.dart';

/// Gelismis filtre paneli: modul (coklu), kullanici, partner (sunucuda aranir)
/// ve tarih araligi. Durum cipleri ve arama [current]'tan korunur.
Future<ActivityFilter?> showActivityFilter(
  BuildContext context, {
  required ActivityFilter current,
  required List<Map<String, dynamic>> users,
  required PartnerSearch search,
}) {
  return showModalBottomSheet<ActivityFilter>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) =>
        _FilterSheet(current: current, users: users, search: search),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet(
      {required this.current, required this.users, required this.search});
  final ActivityFilter current;
  final List<Map<String, dynamic>> users;
  final PartnerSearch search;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ActivityFilter _f = widget.current;

  Future<void> _pick(bool from) async {
    final init = DateTime.tryParse((from ? _f.dateFrom : _f.dateTo) ?? '') ??
        DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: init,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d == null) return;
    final s =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    setState(
        () => _f = from ? _f.copyWith(dateFrom: s) : _f.copyWith(dateTo: s));
  }

  Widget _dateBox(String label, String? value, bool from, {String? error}) =>
      InkWell(
        onTap: () => _pick(from),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            errorMaxLines: 2,
            border: const OutlineInputBorder(),
            suffixIcon: value == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    tooltip: context.l10n.activityFilterRemove(label),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _f = from
                        ? _f.copyWith(dateFrom: null)
                        : _f.copyWith(dateTo: null))),
          ),
          child: Text(value == null
              ? context.l10n.activityFilterNotSelected
              : dayText(value)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.activityFilterTitle,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(l.activityFilterModules, style: context.type.label),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in kActivityModules)
                FilterChip(
                  label: Text(activityModuleLabel(m)),
                  selected: _f.modules.contains(m),
                  onSelected: (on) => setState(() {
                    final next = {..._f.modules};
                    on ? next.add(m) : next.remove(m);
                    _f = _f.copyWith(modules: next);
                  }),
                ),
            ]),
            const SizedBox(height: 14),
            DropdownButtonFormField<String?>(
              initialValue: _f.userId,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: l.activityFilterUser,
                  border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem<String?>(
                    value: null, child: Text(l.activityFilterAnyUser)),
                for (final u in widget.users)
                  DropdownMenuItem<String?>(
                      value: '${u['id']}',
                      child: Text('${u['name'] ?? u['email'] ?? ''}',
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() {
                final name = v == null
                    ? null
                    : widget.users
                        .firstWhere((u) => '${u['id']}' == v,
                            orElse: () => const {})['name']
                        ?.toString();
                _f = _f.copyWith(userId: v, userName: name);
              }),
            ),
            const SizedBox(height: 14),
            Text(l.activityFilterPartner, style: context.type.label),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: PartnerPickerField(
                  name: _f.customerName,
                  search: widget.search,
                  title: l.activityFilterPartnerPick,
                  onPicked: (m) => setState(() => _f = _f.copyWith(
                      customerId: '${m['id']}',
                      customerName: '${m['name'] ?? ''}')),
                ),
              ),
              if (_f.customerId != null)
                IconButton(
                  tooltip: l.activityFilterRemove(l.activityFilterPartner),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() =>
                      _f = _f.copyWith(customerId: null, customerName: null)),
                ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: _dateBox(l.activityFilterFrom, _f.dateFrom, true)),
              const SizedBox(width: 10),
              Expanded(
                  child: _dateBox(l.activityFilterTo, _f.dateTo, false,
                      error: _f.dateRangeInvalid
                          ? l.activityFilterDateOrderError
                          : null)),
            ]),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                HanioButton(l.activityFilterClear,
                    tone: HanioTone.neutral,
                    onPressed: () => Navigator.pop(
                        context,
                        ActivityFilter(
                            state: widget.current.state,
                            query: widget.current.query))),
                HanioButton(l.activityFilterApply,
                    icon: Icons.check,
                    onPressed: _f.dateRangeInvalid
                        ? null
                        : () => Navigator.pop(context, _f)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
