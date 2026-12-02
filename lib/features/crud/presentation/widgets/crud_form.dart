import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../config/module_registry.dart'
    show fieldGroupLabel, fieldLabel, moduleTitle, optionLabel;
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/form_values.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../core/widgets/location_picker.dart';
import '../../../../core/widgets/unsaved_changes_guard.dart';
import '../../../../l10n/l10n.dart';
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
    onDelete: item == null || !config.canWrite
        ? null
        : () => cubit.remove(item['id'] as String),
  );
}

/// Formu genis ekranda ortalanmis kart-dialog, dar ekranda tam sayfa olarak acar.
Future<void> openCrudForm(
  BuildContext context, {
  required ModuleConfig config,
  Map<String, dynamic>? initial,
  required SaveFn onSave,
  DeleteFn? onDelete,
  String? deleteMessage,
}) {
  if (isWide(context)) {
    return showDialog<void>(
      context: context,
      // Kaydedilmemis degisiklik disari dokununca kaybolmasin.
      barrierDismissible: false,
      builder: (dialogCtx) {
        final size = MediaQuery.of(dialogCtx).size;
        final w = size.width < 640 ? size.width - 48 : 600.0;
        final h = size.height * 0.86;
        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: SizedBox(
            width: w,
            height: h,
            child: CrudFormView(
                config: config,
                initial: initial,
                onSave: onSave,
                onDelete: onDelete,
                deleteMessage: deleteMessage,
                showHeader: true),
          ),
        );
      },
    );
  }
  // Kok navigator: form kabugun (dis appbar + alt hub) USTUNE tam sayfa acilir;
  // ic navigator'da acilinca iki baslik ve hub ayni anda gorunuyordu.
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (ctx) {
        final p = ctx.palette;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
            titleTextStyle: context.type.headline.copyWith(color: p.onPrimary),
            title: Text(_titleFor(ctx.l10n, config, initial)),
          ),
          body: CrudFormView(
              config: config,
              initial: initial,
              onSave: onSave,
              onDelete: onDelete,
              deleteMessage: deleteMessage,
              showHeader: false),
        );
      },
    ),
  );
}

String _titleFor(AppLocalizations l, ModuleConfig c, Map? initial) {
  if (!c.canWrite) return moduleTitle(l, c);
  return initial == null ? l.crudFormNewTitle : l.crudFormEditTitle;
}

/// Sayi alani dogrulamasi: bossa (zorunlu degilse) gecer; sayi degilse ya da
/// [max]'i asarsa hata metni. [l] verilmezse Turkce metinler kullanilir.
String? numberFieldError(String? v,
    {bool required = false, num? max, AppLocalizations? l}) {
  final m = l ?? lookupAppLocalizations(const Locale('tr'));
  final t = (v ?? '').trim();
  if (t.isEmpty) return required ? m.crudRequired : null;
  final n = parseNum(t);
  if (n == null) return m.crudNumberInvalid;
  if (n < 0) return m.crudNumberNegative;
  if (max != null && n > max) return m.crudNumberMax(qty(max));
  return null;
}

class CrudFormView extends StatefulWidget {
  const CrudFormView({
    super.key,
    required this.config,
    required this.onSave,
    this.initial,
    this.onDelete,
    this.deleteMessage,
    this.showHeader = false,
  });

  final ModuleConfig config;
  final Map<String, dynamic>? initial;
  final SaveFn onSave;
  final DeleteFn? onDelete;

  /// Silme onayinda gosterilen sonuc metni.
  final String? deleteMessage;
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
  final _dateTimes = <String, DateTime?>{};
  final _dates = <String, DateTime?>{};
  bool _submitting = false;
  bool _dirty = false;
  String? _error;

  bool get _readOnly => !widget.config.canWrite;
  bool get _editing => widget.initial != null;
  bool get _canDelete => widget.onDelete != null && widget.config.canWrite;

  void _markDirty() {
    if (!_dirty && mounted) setState(() => _dirty = true);
  }

  @override
  void initState() {
    super.initState();
    for (final f in widget.config.fields) {
      final v = widget.initial?[f.key];
      switch (f.type) {
        case FieldType.select:
          _selects[f.key] = (f.options?.contains(v?.toString()) ?? false)
              ? v.toString()
              : null;
        case FieldType.toggle:
          _toggles[f.key] = (v ?? f.defaultBool) == true;
        case FieldType.location:
          _locLat[f.key] = _toDouble(widget.initial?[f.latKey]);
          _locLng[f.key] = _toDouble(widget.initial?[f.lngKey]);
        case FieldType.dateTime:
          final d = DateTime.tryParse(v?.toString() ?? '');
          // UTC gece yarisi saatsiz (gun) kayittir: yerel gunun 00:00'i olarak
          // acilir (03:00 gibi kaymis saat gosterilmez).
          _dateTimes[f.key] = d == null
              ? null
              : (d.isUtc && d.hour == 0 && d.minute == 0 && d.second == 0)
                  ? DateTime(d.year, d.month, d.day)
                  : d.toLocal();
        case FieldType.date:
          final s = v?.toString() ?? '';
          // Yalniz-tarih alani: saat dilimi kaymasin diye gun kismi okunur.
          final d =
              s.length >= 10 ? DateTime.tryParse(s.substring(0, 10)) : null;
          _dates[f.key] = d;
          _controllers[f.key] =
              TextEditingController(text: d == null ? '' : dayText(d));
        case FieldType.number:
          _controllers[f.key] = TextEditingController(text: numToInput(v))
            ..addListener(_markDirty);
        default:
          _controllers[f.key] = TextEditingController(text: v?.toString() ?? '')
            ..addListener(_markDirty);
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
      final g = f.group ?? '';
      if (!map.containsKey(g)) {
        map[g] = [];
        order.add(g);
      }
      map[g]!.add(f);
    }
    return [for (final g in order) MapEntry(g, map[g]!)];
  }

  /// Klavyeyle ilerlenen son metin alani (textInputAction: done).
  String? get _lastTextKey {
    String? last;
    for (final f in widget.config.fields) {
      if (const {
        FieldType.text,
        FieldType.number,
        FieldType.email,
        FieldType.phone,
      }.contains(f.type)) {
        last = f.key;
      }
    }
    return last;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final groups = _groups;
    final single = groups.length == 1 && groups.first.key.isEmpty;

    return UnsavedChangesGuard(
      dirty: _dirty && !_submitting,
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            if (widget.showHeader)
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.line))),
                child: Row(children: [
                  Expanded(
                      child: Text(
                          _titleFor(
                              context.l10n, widget.config, widget.initial),
                          style: Theme.of(context).textTheme.titleLarge)),
                  IconButton(
                      tooltip: context.l10n.commonClose,
                      icon: const Icon(Icons.close),
                      onPressed: _submitting ? null : _cancel),
                ]),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      for (final g in groups)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _sectionCard(
                              single
                                  ? null
                                  : (g.key.isEmpty
                                      ? context.l10n.crudFormGroupGeneral
                                      : fieldGroupLabel(context.l10n, g.key)),
                              g.value),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_error != null)
              Container(
                width: double.infinity,
                color: p.dangerBg,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text(_error!,
                    style: context.type.bodySm.copyWith(
                        color: p.danger, fontWeight: FontWeight.w600)),
              ),
            // Kaydet her zaman gorunur (sabit alt serit).
            HanioBottomBar(child: _actions(context)),
          ],
        ),
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    return Row(children: [
      if (_canDelete)
        TextButton.icon(
          onPressed: _submitting ? null : _delete,
          icon: Icon(Icons.delete_outline, color: p.danger, size: 20),
          label: Text(l.crudDelete, style: TextStyle(color: p.danger)),
        ),
      const Spacer(),
      TextButton(
          onPressed: _submitting ? null : _cancel,
          child: Text(
              widget.config.canWrite ? l.commonCancelForm : l.commonClose)),
      if (widget.config.canWrite) ...[
        const SizedBox(width: 8),
        HanioButton(l.commonSave, onPressed: _submit, loading: _submitting),
      ],
    ]);
  }

  Future<void> _cancel() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.of(context).pop();
  }

  Widget _sectionCard(String? title, List<FieldDef> fields) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[
          Row(children: [
            Container(
                width: 3,
                height: 14,
                decoration: BoxDecoration(
                    color: p.primary, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Text(trUpper(title),
                style: context.type.caption
                    .copyWith(fontWeight: FontWeight.w700, letterSpacing: .4)),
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
      final pairable = wide &&
          f.half &&
          f.type != FieldType.location &&
          f.type != FieldType.multiline;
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

  String _name(FieldDef f) => fieldLabel(context.l10n, widget.config, f);

  String _label(FieldDef f) => f.required ? '${_name(f)} *' : _name(f);

  Widget _buildField(FieldDef f) {
    switch (f.type) {
      case FieldType.select:
        return DropdownButtonFormField<String>(
          initialValue: _selects[f.key],
          isExpanded: true,
          decoration: InputDecoration(labelText: _label(f)),
          items: [
            for (final o in f.options ?? const [])
              DropdownMenuItem(
                  value: o,
                  child: Text(optionLabel(context.l10n, widget.config, f, o))),
          ],
          onChanged: _readOnly
              ? null
              : (v) => setState(() {
                    _selects[f.key] = v;
                    _dirty = true;
                  }),
          validator: (v) => (f.required && (v == null || v.isEmpty))
              ? context.l10n.crudRequired
              : null,
        );
      case FieldType.toggle:
        final p = context.palette;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.line),
          ),
          child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                title: Text(_name(f), style: context.type.body),
                value: _toggles[f.key] ?? false,
                onChanged: _readOnly
                    ? null
                    : (v) => setState(() {
                          _toggles[f.key] = v;
                          _dirty = true;
                        }),
              )),
        );
      case FieldType.location:
        return LocationPickerField(
          label: _name(f),
          lat: _locLat[f.key],
          lng: _locLng[f.key],
          enabled: !_readOnly,
          onChanged: (lat, lng) => setState(() {
            _locLat[f.key] = lat;
            _locLng[f.key] = lng;
            _dirty = true;
          }),
        );
      case FieldType.date:
        return TextFormField(
          controller: _controllers[f.key],
          readOnly: true,
          decoration: InputDecoration(
            labelText: _label(f),
            suffixIcon: _dates[f.key] != null && !_readOnly && !f.required
                ? IconButton(
                    tooltip: context.l10n.crudClearField,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _dates[f.key] = null;
                      _controllers[f.key]!.text = '';
                      _dirty = true;
                    }),
                  )
                : const Icon(Icons.calendar_today_outlined, size: 18),
          ),
          onTap: _readOnly ? null : () => _pickDate(f),
          validator: (_) => (f.required && _dates[f.key] == null)
              ? context.l10n.crudRequired
              : null,
        );
      case FieldType.dateTime:
        final v = _dateTimes[f.key];
        return FormField<DateTime>(
          initialValue: v,
          validator: (_) {
            final cur = _dateTimes[f.key];
            if (f.required && cur == null) return context.l10n.crudRequired;
            final before = f.notBefore == null ? null : _dateTimes[f.notBefore];
            if (cur != null && before != null && cur.isBefore(before)) {
              return context.l10n.crudRangeOrder;
            }
            return null;
          },
          builder: (state) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _readOnly ? null : () => _pickDateTime(f),
            child: InputDecorator(
              isEmpty: v == null,
              decoration: InputDecoration(
                labelText: _label(f),
                errorText: state.errorText,
                suffixIcon: v != null && !_readOnly
                    ? IconButton(
                        tooltip: context.l10n.crudClearField,
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _dateTimes[f.key] = null;
                          _dirty = true;
                        }),
                      )
                    : const Icon(Icons.event_outlined, size: 18),
              ),
              child: v == null ? null : Text(_dateTimeText(v)),
            ),
          ),
        );
      default:
        final multiline = f.type == FieldType.multiline;
        return TextFormField(
          controller: _controllers[f.key],
          readOnly: _readOnly,
          keyboardType: switch (f.type) {
            FieldType.number =>
              const TextInputType.numberWithOptions(decimal: true),
            FieldType.email => TextInputType.emailAddress,
            FieldType.phone => TextInputType.phone,
            FieldType.multiline => TextInputType.multiline,
            _ => TextInputType.text,
          },
          textInputAction: multiline
              ? TextInputAction.newline
              : (f.key == _lastTextKey
                  ? TextInputAction.done
                  : TextInputAction.next),
          autofillHints: switch (f.type) {
            FieldType.email => const [AutofillHints.email],
            FieldType.phone => const [AutofillHints.telephoneNumber],
            _ => null,
          },
          inputFormatters: [
            if (f.type == FieldType.number) ThousandsInputFormatter(),
            LengthLimitingTextInputFormatter(multiline ? 2000 : 255),
          ],
          maxLines: multiline ? 4 : 1,
          decoration: InputDecoration(labelText: _label(f)),
          validator: (v) => switch (f.type) {
            FieldType.number => numberFieldError(v,
                required: f.required, max: f.max, l: context.l10n),
            FieldType.email => emailText(v, required: f.required),
            FieldType.phone => phoneText(v, required: f.required),
            _ => f.required
                ? requiredText(v, message: context.l10n.crudRequired)
                : null,
          },
        );
    }
  }

  Future<void> _pickDate(FieldDef f) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dates[f.key] ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _dates[f.key] = picked;
        _controllers[f.key]!.text = dayText(picked);
        _dirty = true;
      });
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// "14.10.2026 15:30"; saat 00:00 ise yalniz gun.
  static String _dateTimeText(DateTime d) {
    final day = '${_two(d.day)}.${_two(d.month)}.${d.year}';
    return d.hour == 0 && d.minute == 0
        ? day
        : '$day ${_two(d.hour)}:${_two(d.minute)}';
  }

  /// Once gun, ardindan saat. Saat secimi vazgecilirse gun saatsiz (00:00) kalir.
  Future<void> _pickDateTime(FieldDef f) async {
    final current = _dateTimes[f.key];
    final day = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (day == null || !mounted) return;
    final hasTime =
        current != null && (current.hour != 0 || current.minute != 0);
    final time = await showTimePicker(
      context: context,
      initialTime: hasTime
          ? TimeOfDay.fromDateTime(current)
          : const TimeOfDay(hour: 9, minute: 0),
      helpText: context.l10n.crudTimeHelp,
      cancelText: context.l10n.crudTimeSkip,
      builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
          child: child!),
    );
    if (!mounted) return;
    setState(() {
      _dateTimes[f.key] = DateTime(
          day.year, day.month, day.day, time?.hour ?? 0, time?.minute ?? 0);
      _dirty = true;
    });
  }

  /// Duzenlemede bos birakilan alan da gonderilir (null), boylece kullanici
  /// bir degeri silebilir. Sayi kolonlari NOT NULL oldugundan bos sayi 0 gider.
  Map<String, dynamic> _collect() {
    final body = <String, dynamic>{};
    final editing = _editing;
    for (final f in widget.config.fields) {
      switch (f.type) {
        case FieldType.select:
          putValue(body, f.key, _selects[f.key], editing: editing);
        case FieldType.toggle:
          body[f.key] = _toggles[f.key] ?? false;
        case FieldType.number:
          final n = parseNum(_controllers[f.key]!.text);
          if (n != null) {
            body[f.key] = n == n.roundToDouble() ? n.toInt() : n;
          } else if (editing) {
            body[f.key] = 0;
          }
        case FieldType.location:
          body[f.latKey] = _locLat[f.key];
          body[f.lngKey] = _locLng[f.key];
        case FieldType.date:
          final d = _dates[f.key];
          putValue(
              body,
              f.key,
              d == null
                  ? null
                  : '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}T00:00:00Z',
              editing: editing);
        case FieldType.dateTime:
          putValue(body, f.key, _dateTimes[f.key]?.toUtc().toIso8601String(),
              editing: editing);
        default:
          putText(body, f.key, _controllers[f.key]!.text, editing: editing);
      }
    }
    return body;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _error = context.l10n.crudFormInvalid);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final err = await widget.onSave(_collect());
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err == null) {
      _dirty = false;
      Navigator.of(context).pop(true);
    } else {
      // SnackBar diyalogun arkasinda kalir; hata formda gosterilir.
      setState(() => _error = err);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(context,
        title: context.l10n.crudDeleteTitle,
        message: widget.deleteMessage ?? context.l10n.crudDeleteMessage,
        confirmLabel: context.l10n.crudDelete);
    if (!ok || !mounted) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final err = await widget.onDelete!.call();
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err == null) {
      _dirty = false;
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = err);
    }
  }
}
