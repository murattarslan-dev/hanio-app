import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/form_values.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';

/// Prototipteki "Kişi Ekle" diyalogu (pplOpen).
///
/// Kayit diyalog icinde yapilir: [onSave] doldurulan govdeyle cagrilir, istek
/// surerken dugme kilitlidir; hata diyalogda satir ici gosterilir ve girilen
/// bilgi kaybolmaz. Diyalog yalniz basarida kapanir ve true doner.
Future<bool> showPartnerContactDialog(
  BuildContext context, {
  Map<String, dynamic>? contact,
  required Future<void> Function(Map<String, dynamic> body) onSave,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ContactDialog(contact: contact, onSave: onSave),
  );
  return ok == true;
}

class _ContactDialog extends StatefulWidget {
  const _ContactDialog({this.contact, required this.onSave});
  final Map<String, dynamic>? contact;
  final Future<void> Function(Map<String, dynamic> body) onSave;

  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<_ContactDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: _initial('name'));
  late final _role = TextEditingController(text: _initial('title'));
  late final _phone = TextEditingController(text: _initial('phone'));
  late final _email = TextEditingController(text: _initial('email'));
  bool _dirty = false;
  bool _saving = false;
  String? _error;

  String _initial(String k) => (widget.contact?[k] ?? '').toString();

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _role, _phone, _email]) {
      c.addListener(_markDirty);
    }
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_saving) return;
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'title': _role.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      // Duzenlemede mevcut deger korunur (prototipte bu alan yok).
      if (widget.contact?['is_primary'] != null)
        'is_primary': widget.contact!['is_primary'],
    };
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    final phone = HanioField(
      label: context.l10n.partnersInfoPhone,
      child: TextFormField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.telephoneNumber],
        validator: phoneText,
        decoration:
            InputDecoration(hintText: context.l10n.partnersContactPhoneHint),
      ),
    );
    final email = HanioField(
      label: context.l10n.partnersInfoEmail,
      child: TextFormField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        validator: emailText,
        onFieldSubmitted: (_) => _save(),
        decoration:
            InputDecoration(hintText: context.l10n.partnersContactEmailHint),
      ),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Container(
          width: width - 40 < 420 ? width - 40 : 420,
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.86),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.line2),
            boxShadow: p.shadowMd,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _header(p),
            Flexible(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                  child: Column(children: [
                    HanioField(
                      label: context.l10n.partnersFormContactPersonHint,
                      child: TextFormField(
                        controller: _name,
                        autofocus: true,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        validator: (v) => requiredText(v),
                        decoration: InputDecoration(
                            hintText: context.l10n.partnersContactNameHint),
                      ),
                    ),
                    const SizedBox(height: 14),
                    HanioField(
                      label: context.l10n.partnersContactRoleLabel,
                      child: TextFormField(
                        controller: _role,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                            hintText: context.l10n.partnersContactRoleHint),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Dar ekranda telefon ve e-posta alt alta.
                    LayoutBuilder(builder: (context, c) {
                      if (c.maxWidth < 400) {
                        return Column(children: [
                          phone,
                          const SizedBox(height: 14),
                          email,
                        ]);
                      }
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: phone),
                            const SizedBox(width: 12),
                            Expanded(child: email),
                          ]);
                    }),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.dangerBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(_error!,
                            style:
                                context.type.bodySm.copyWith(color: p.danger)),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                        flex: 10,
                        child: HanioButton(context.l10n.commonCancelForm,
                            tone: HanioTone.neutral,
                            expand: true,
                            onPressed: _saving ? null : _cancel),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                          flex: 14,
                          child: HanioButton(context.l10n.commonSave,
                              expand: true,
                              loading: _saving,
                              onPressed: _save)),
                    ]),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header(AppPalette p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 14, 14, 14),
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.person_add_alt_1_outlined,
              size: 19, color: p.primaryInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                widget.contact == null
                    ? context.l10n.partnersContactAddWide
                    : context.l10n.partnersContactEditTitle,
                style: context.type.title),
            Text(context.l10n.partnersContactDialogSubtitle,
                style: context.type.label
                    .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
          ]),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: context.l10n.commonClose,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: _saving ? null : _cancel,
          icon: Icon(Icons.close, size: 20, color: p.ink2),
        ),
      ]),
    );
  }
}
