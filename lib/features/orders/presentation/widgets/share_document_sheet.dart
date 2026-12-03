import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/contact_links.dart';
import '../../../../l10n/l10n.dart';
import '../../data/document_share.dart';
import '../../data/order_repository.dart';
import '../../logic/order_document.dart';
import '../order_labels.dart';

/// Belgeyi (teklif / satis ozeti PDF'i) hizlica iletir: once kanal (e-posta /
/// WhatsApp), sonra alici (teklifteki yetkili kisi one cikar; diger yetkililer,
/// firma ya da elle girilen biri), mesaj ve gonder.
///
/// PDF cihazda uretilir ve [DocumentShare] ile cihazdaki e-posta uygulamasi /
/// WhatsApp, alici ve mesaj dolu olarak acilir (gonderimi kullanici tamamlar).
Future<void> showShareDocumentSheet(BuildContext context,
        {required OrderDocument document}) =>
    _open(context, Future.value(document));

/// Belge verisini kendisi yukler (siparis detayindan hizli aksiyon).
Future<void> showShareOrderSheet(
        BuildContext context, Map<String, dynamic> order) =>
    _open(context, OrderDocument.load(order, OrderRepository()));

/// Siparise ait hazir bir PDF'i (imzali teklif/sozlesme, imzali belge)
/// ayni alici secimiyle gonderir: alicilar siparisin carisinden gelir,
/// belge adi ve mesajdaki ad [title] / [phrase] olur.
Future<void> showSharePdfSheet(
  BuildContext context,
  Map<String, dynamic> order, {
  required String title,
  required String phrase,
  required String fileName,
  required Future<Uint8List> Function() pdf,
}) =>
    _open(context, OrderDocument.load(order, OrderRepository()),
        file: _SharedFile(
            title: title, phrase: phrase, fileName: fileName, pdf: pdf));

/// Siparis belgesi yerine gonderilecek hazir PDF.
class _SharedFile {
  const _SharedFile(
      {required this.title,
      required this.phrase,
      required this.fileName,
      required this.pdf});
  final String title;
  final String phrase;
  final String fileName;
  final Future<Uint8List> Function() pdf;
}

Future<void> _open(BuildContext context, Future<OrderDocument> doc,
        {_SharedFile? file}) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _ShareSheet(doc: doc, file: file),
    );

enum _Channel { email, whatsapp }

/// Alici secenegi. [custom]: "Başka biri" (elle giris).
class _Recipient {
  const _Recipient(
      {required this.name,
      this.tag,
      this.email = '',
      this.phone = '',
      this.custom = false,
      this.orderContact = false});
  final String name;
  final String? tag;
  final String email;
  final String phone;
  final bool custom;

  /// Teklifteki yetkili (etiketi vurgulu gosterilir).
  final bool orderContact;

  String target(_Channel ch) => ch == _Channel.email ? email : phone;
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.doc, this.file});
  final Future<OrderDocument> doc;
  final _SharedFile? file;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _share = const DocumentShare();
  final _customC = TextEditingController();
  final _subjectC = TextEditingController();
  final _messageC = TextEditingController();

  OrderDocument? _doc;
  String? _error;
  _Channel? _channel;
  List<_Recipient> _recipients = const [];
  int _selected = 0;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    widget.doc.then((d) {
      if (!mounted) return;
      setState(() {
        _doc = d;
        _recipients = _buildRecipients(d);
      });
    }).catchError((Object e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    });
  }

  @override
  void dispose() {
    _customC.dispose();
    _subjectC.dispose();
    _messageC.dispose();
    super.dispose();
  }

  static String _s(dynamic v) => (v ?? '').toString().trim();

  /// Teklifteki yetkili kisi en ustte; sonra diger yetkililer, firma, "Başka biri".
  List<_Recipient> _buildRecipients(OrderDocument d) {
    final l = context.l10n;
    final out = <_Recipient>[];
    final oc = d.orderContact;
    _Recipient ofContact(Map c, String? tag, {bool primary = false}) =>
        _Recipient(
          name: _s(c['name']),
          tag: tag ?? (_s(c['title']).isEmpty ? null : _s(c['title'])),
          email: _s(c['email']),
          phone: _s(c['phone']).isNotEmpty ? _s(c['phone']) : _s(c['phone2']),
          orderContact: primary,
        );
    if (oc != null) {
      out.add(ofContact(oc, l.ordersShareOrderContactTag, primary: true));
    }
    for (final c in d.contacts) {
      if (oc != null && '${c['id']}' == '${oc['id']}') continue;
      out.add(ofContact(c, null));
    }
    final cu = d.customer;
    if (_s(cu['name']).isNotEmpty) {
      out.add(_Recipient(
        name: _s(cu['name']),
        tag: l.ordersShareCompanyTag,
        email: _s(cu['email']),
        phone: _s(cu['whatsapp']).isNotEmpty
            ? _s(cu['whatsapp'])
            : _s(cu['phone']),
      ));
    }
    out.add(_Recipient(name: l.ordersShareSomeoneElse, custom: true));
    return out;
  }

  _Recipient get _recipient => _recipients[_selected];

  String get _target =>
      _recipient.custom ? _customC.text.trim() : _recipient.target(_channel!);

  bool _usable(_Recipient r) => r.custom || r.target(_channel!).isNotEmpty;

  void _pickChannel(_Channel ch) {
    setState(() {
      _channel = ch;
      // Teklifteki yetkili (ya da ilk uygun alici) secili gelsin.
      final i = _recipients.indexWhere(_usable);
      _selected = i < 0 ? _recipients.length - 1 : i;
      _fillMessage();
    });
  }

  void _pickRecipient(int i) => setState(() {
        _selected = i;
        _fillMessage();
      });

  /// Varsayilan konu/mesaj (alici adiyla); kullanici duzenleyebilir.
  void _fillMessage() {
    final d = _doc!;
    final l = context.l10n;
    final company = _s(d.company['name']);
    final code = _s(d.order['code']);
    final file = widget.file;
    // Teklif / Satis Ozeti / Alis Ozeti ya da hazir belgenin adi.
    final title = file?.title ?? docKindTitle(l, d.kind);
    final phrase = file?.phrase ?? title.toLowerCase();
    final who = _recipient.custom ? '' : ' ${_recipient.name}';
    final sign = [
      if (d.preparedBy.isNotEmpty) d.preparedBy,
      if (company.isNotEmpty) company
    ].join('\n');
    _subjectC.text = [
      if (company.isNotEmpty) company,
      code.isEmpty ? title : '$title $code'
    ].join(' - ');
    _messageC.text = _channel == _Channel.email
        ? l.ordersShareEmailBody(who, title, sign)
        : l.ordersShareWhatsappBody(
            who, company.isEmpty ? '' : '$company ', phrase);
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _send() async {
    final d = _doc!;
    final l = context.l10n;
    final to = _target;
    if (_channel == _Channel.email && !emailPattern.hasMatch(to)) {
      return _snack(l.ordersShareInvalidEmail);
    }
    if (_channel == _Channel.whatsapp && whatsappNumber(to).length < 10) {
      return _snack(l.ordersShareInvalidPhone);
    }
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      final file = widget.file;
      final pdf = await (file?.pdf ?? d.pdf)();
      final fileName = file?.fileName ?? d.fileName;
      final opened = _channel == _Channel.email
          ? await _share.email(
              pdf: pdf,
              fileName: fileName,
              to: to,
              subject: _subjectC.text.trim(),
              text: _messageC.text.trim())
          : await _share.whatsapp(
              pdf: pdf,
              fileName: fileName,
              phone: whatsappNumber(to),
              text: _messageC.text.trim());
      if (!opened) {
        if (!mounted) return;
        setState(() => _sending = false);
        return _snack(_channel == _Channel.email
            ? l.ordersShareNoMailApp
            : l.ordersShareNoWhatsapp);
      }
      nav.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger.showSnackBar(
          SnackBar(content: Text(l.ordersShareFailed(apiErrorMessage(e)))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    Widget body;
    if (_error != null) {
      body = Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, style: TextStyle(color: p.danger)));
    } else if (_doc == null) {
      body = const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()));
    } else if (_channel == null) {
      body = _channelStep(p);
    } else {
      body = _recipientStep(p);
    }
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: body),
    );
  }

  Widget _channelStep(AppPalette p) {
    final d = _doc!;
    final l = context.l10n;
    Widget card(_Channel ch, IconData icon, String title, String sub) =>
        Expanded(
          child: InkWell(
            onTap: () => _pickChannel(ch),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line2),
              ),
              child: Column(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                      color: p.primaryTint,
                      borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: p.primaryInk),
                ),
                const SizedBox(height: 10),
                Text(title, style: context.type.button),
                const SizedBox(height: 3),
                Text(sub,
                    textAlign: TextAlign.center, style: context.type.caption),
              ]),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          l.ordersShareSendTitle(widget.file?.title ?? docKindTitle(l, d.kind)),
          style: context.type.subtitle),
      const SizedBox(height: 3),
      Text(widget.file?.fileName ?? d.fileName,
          style: context.type.label
              .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
      const SizedBox(height: 16),
      IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        card(_Channel.email, Icons.mail_outline, l.ordersShareEmail,
            l.ordersShareEmailHint),
        const SizedBox(width: 10),
        card(_Channel.whatsapp, Icons.chat_outlined, l.ordersShareWhatsapp,
            l.ordersShareWhatsappHint),
      ])),
    ]);
  }

  Widget _recipientStep(AppPalette p) {
    final email = _channel == _Channel.email;
    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconButton(
          tooltip: l.ordersShareChannelBack,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.arrow_back),
          onPressed: _sending ? null : () => setState(() => _channel = null),
        ),
        Icon(email ? Icons.mail_outline : Icons.chat_outlined,
            size: 20, color: p.primary),
        const SizedBox(width: 6),
        Text(email ? l.ordersShareViaEmail : l.ordersShareViaWhatsapp,
            style: context.type.subtitle),
      ]),
      const SizedBox(height: 8),
      Text(l.ordersShareTo,
          style: context.type.caption
              .copyWith(fontWeight: FontWeight.w800, letterSpacing: .6)),
      const SizedBox(height: 4),
      RadioGroup<int>(
        groupValue: _selected,
        onChanged: (v) {
          if (v != null && !_sending) _pickRecipient(v);
        },
        child: Column(children: [
          for (var i = 0; i < _recipients.length; i++) _recipientTile(p, i)
        ]),
      ),
      if (_recipient.custom) ...[
        const SizedBox(height: 6),
        TextField(
          controller: _customC,
          autofocus: true,
          keyboardType:
              email ? TextInputType.emailAddress : TextInputType.phone,
          decoration: InputDecoration(
            isDense: true,
            border: const OutlineInputBorder(),
            labelText:
                email ? l.ordersShareEmailAddress : l.ordersSharePhoneLabel,
          ),
        ),
      ],
      const SizedBox(height: 14),
      if (email) ...[
        TextField(
          controller: _subjectC,
          decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: l.ordersShareSubject),
        ),
        const SizedBox(height: 10),
      ],
      TextField(
        controller: _messageC,
        minLines: 3,
        maxLines: 8,
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          labelText: l.ordersShareMessage,
          helperText:
              email ? l.ordersShareEmailHelper : l.ordersShareWhatsappHelper,
        ),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: _sending ? null : _send,
        icon: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.open_in_new),
        label: Text(email ? l.ordersShareOpenEmail : l.ordersShareOpenWhatsapp),
        style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 13)),
      ),
    ]);
  }

  Widget _recipientTile(AppPalette p, int i) {
    final r = _recipients[i];
    final l = context.l10n;
    final ok = _usable(r);
    final target = r.custom
        ? (_channel == _Channel.email
            ? l.ordersShareWriteEmail
            : l.ordersShareWritePhone)
        : r.target(_channel!);
    return RadioListTile<int>(
      value: i,
      enabled: ok && !_sending,
      dense: true,
      contentPadding: EdgeInsets.zero,
      activeColor: p.primary,
      title: Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(r.name,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ok ? p.onSurface : p.ink3)),
            if (r.tag != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: r.orderContact ? p.primaryTint : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(r.tag!,
                    style: context.type.micro.copyWith(
                        fontWeight: FontWeight.w800,
                        color: r.orderContact ? p.primaryInk : p.ink2)),
              ),
          ]),
      subtitle: Text(
        ok
            ? target
            : (_channel == _Channel.email
                ? l.ordersShareNoEmail
                : l.ordersShareNoPhone),
        style: context.type.caption,
      ),
    );
  }
}
