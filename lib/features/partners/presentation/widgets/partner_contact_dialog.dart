import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_ui.dart';

/// Prototipteki "Kişi Ekle" diyalogu (pplOpen).
/// Kaydedilirse doldurulmus alanlari dondurur, vazgecilirse null.
Future<Map<String, dynamic>?> showPartnerContactDialog(
  BuildContext context, {
  Map<String, dynamic>? contact,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _ContactDialog(contact: contact),
  );
}

/// Silme onayi (prototipte cop kutusu ikonu). Onaylanirsa true doner.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Sil',
}) async {
  final p = context.palette;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(title,
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w800, color: p.onSurface)),
      content: Text(message, style: TextStyle(fontSize: 13.5, color: p.ink2)),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      actions: [
        HanioButton('Vazgeç',
            tone: HanioTone.neutral,
            onPressed: () => Navigator.pop(ctx, false)),
        const SizedBox(width: 8),
        Material(
          color: p.danger,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(ctx, true),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              child: Text(confirmLabel,
                  style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}

class _ContactDialog extends StatefulWidget {
  const _ContactDialog({this.contact});
  final Map<String, dynamic>? contact;

  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<_ContactDialog> {
  late final _name = TextEditingController(text: _initial('name'));
  late final _role = TextEditingController(text: _initial('title'));
  late final _phone = TextEditingController(text: _initial('phone'));
  late final _email = TextEditingController(text: _initial('email'));
  bool _touched = false;

  String _initial(String k) => (widget.contact?[k] ?? '').toString();

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _touched = true);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'name': _name.text.trim(),
      'title': _role.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      // Duzenlemede mevcut deger korunur (prototipte bu alan yok).
      if (widget.contact?['is_primary'] != null)
        'is_primary': widget.contact!['is_primary'],
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: width - 40 < 420 ? width - 40 : 420,
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: Column(children: [
                HanioField(
                  label: 'Ad Soyad',
                  child: TextField(
                    controller: _name,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Örn. Merve Yılmaz',
                      errorText: _touched && _name.text.trim().isEmpty
                          ? 'Zorunlu'
                          : null,
                    ),
                    onChanged: (_) => _touched ? setState(() {}) : null,
                  ),
                ),
                const SizedBox(height: 14),
                HanioField(
                  label: 'Görevi',
                  child: TextField(
                    controller: _role,
                    decoration:
                        const InputDecoration(hintText: 'Örn. Satın Alma'),
                  ),
                ),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: HanioField(
                      label: 'Telefon',
                      child: TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration:
                            const InputDecoration(hintText: '0532 000 00 00'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: HanioField(
                      label: 'E-posta',
                      child: TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration:
                            const InputDecoration(hintText: 'ad@firma.com'),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    flex: 10,
                    child: HanioButton('Vazgeç',
                        tone: HanioTone.neutral,
                        expand: true,
                        onPressed: () => Navigator.pop(context)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                      flex: 14,
                      child: HanioButton('Kaydet',
                          expand: true, onPressed: _save)),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(AppPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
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
            Text(widget.contact == null ? 'Kişi Ekle' : 'Kişiyi Düzenle',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            Text('Firmada iletişim kurulacak kişi',
                style: TextStyle(fontSize: 12.5, color: p.ink3)),
          ]),
        ),
        const SizedBox(width: 8),
        Material(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Navigator.pop(context),
            child: SizedBox(
                width: 34,
                height: 34,
                child: Icon(Icons.close, size: 18, color: p.ink2)),
          ),
        ),
      ]),
    );
  }
}
