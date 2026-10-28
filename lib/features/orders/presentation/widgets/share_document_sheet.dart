import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/document_share.dart';
import '../../data/order_repository.dart';
import '../../logic/order_document.dart';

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

Future<void> _open(BuildContext context, Future<OrderDocument> doc) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _ShareSheet(doc: doc),
    );

/// WhatsApp (wa.me) icin numara: yalniz rakam, ulke kodlu. TR yerel
/// formatlari (05xx..., 5xx...) 90 ile tamamlanir.
String whatsappNumber(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = '90${d.substring(1)}';
  if (d.length == 10 && d.startsWith('5')) d = '90$d';
  return d;
}

enum _Channel { email, whatsapp }

/// Alici secenegi. [custom]: "Başka biri" (elle giris).
class _Recipient {
  const _Recipient(
      {required this.name,
      this.tag,
      this.email = '',
      this.phone = '',
      this.custom = false});
  final String name;
  final String? tag;
  final String email;
  final String phone;
  final bool custom;

  String target(_Channel ch) => ch == _Channel.email ? email : phone;
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.doc});
  final Future<OrderDocument> doc;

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
    final out = <_Recipient>[];
    final oc = d.orderContact;
    _Recipient ofContact(Map c, String? tag) => _Recipient(
          name: _s(c['name']),
          tag: tag ?? (_s(c['title']).isEmpty ? null : _s(c['title'])),
          email: _s(c['email']),
          phone: _s(c['phone']).isNotEmpty ? _s(c['phone']) : _s(c['phone2']),
        );
    if (oc != null) out.add(ofContact(oc, 'Teklifteki yetkili'));
    for (final c in d.contacts) {
      if (oc != null && '${c['id']}' == '${oc['id']}') continue;
      out.add(ofContact(c, null));
    }
    final cu = d.customer;
    if (_s(cu['name']).isNotEmpty) {
      out.add(_Recipient(
        name: _s(cu['name']),
        tag: 'Firma',
        email: _s(cu['email']),
        phone: _s(cu['whatsapp']).isNotEmpty
            ? _s(cu['whatsapp'])
            : _s(cu['phone']),
      ));
    }
    out.add(const _Recipient(name: 'Başka biri', custom: true));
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
    final company = _s(d.company['name']);
    final code = _s(d.order['code']);
    final title = d.kind.screenTitle; // Teklif / Satış Özeti / Alış Özeti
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
        ? 'Merhaba$who,\n\n$title belgemizi ekte bilgilerinize sunarız.\n\nİyi çalışmalar,\n$sign'
        : 'Merhaba$who, ${company.isEmpty ? '' : '$company '}${title.toLowerCase()} belgemizi ekte iletiyoruz.';
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _send() async {
    final d = _doc!;
    final to = _target;
    if (_channel == _Channel.email && !_emailRe.hasMatch(to)) {
      return _snack('Geçerli bir e-posta adresi girin');
    }
    if (_channel == _Channel.whatsapp && whatsappNumber(to).length < 10) {
      return _snack('Geçerli bir telefon numarası girin');
    }
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      final pdf = await d.pdf();
      final opened = _channel == _Channel.email
          ? await _share.email(
              pdf: pdf,
              fileName: d.fileName,
              to: to,
              subject: _subjectC.text.trim(),
              text: _messageC.text.trim())
          : await _share.whatsapp(
              pdf: pdf,
              fileName: d.fileName,
              phone: whatsappNumber(to),
              text: _messageC.text.trim());
      if (!opened) {
        if (!mounted) return;
        setState(() => _sending = false);
        return _snack(_channel == _Channel.email
            ? 'Cihazda e-posta uygulaması bulunamadı'
            : 'WhatsApp yüklü değil');
      }
      nav.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger.showSnackBar(
          SnackBar(content: Text('Paylaşılamadı: ${apiErrorMessage(e)}')));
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
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: p.onSurface)),
                const SizedBox(height: 3),
                Text(sub,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: p.ink3)),
              ]),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${d.kind.screenTitle} gönder',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w800, color: p.onSurface)),
      const SizedBox(height: 3),
      Text(d.fileName, style: TextStyle(fontSize: 12.5, color: p.ink3)),
      const SizedBox(height: 16),
      IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        card(_Channel.email, Icons.mail_outline, 'E-posta',
            'PDF ekli, e-posta uygulamasında'),
        const SizedBox(width: 10),
        card(_Channel.whatsapp, Icons.chat_outlined, 'WhatsApp',
            'PDF ekli, kişinin sohbetinde'),
      ])),
    ]);
  }

  Widget _recipientStep(AppPalette p) {
    final email = _channel == _Channel.email;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconButton(
          tooltip: 'Kanal seç',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.arrow_back),
          onPressed: _sending ? null : () => setState(() => _channel = null),
        ),
        Icon(email ? Icons.mail_outline : Icons.chat_outlined,
            size: 20, color: p.primary),
        const SizedBox(width: 6),
        Text(email ? 'E-posta ile gönder' : 'WhatsApp ile gönder',
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
      const SizedBox(height: 8),
      Text('KİME',
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: .6,
              color: p.ink3)),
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
                email ? 'E-posta adresi' : 'Telefon (ör. 0532 123 45 67)',
          ),
        ),
      ],
      const SizedBox(height: 14),
      if (email) ...[
        TextField(
          controller: _subjectC,
          decoration: const InputDecoration(
              isDense: true, border: OutlineInputBorder(), labelText: 'Konu'),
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
          labelText: 'Mesaj',
          helperText: email
              ? 'E-posta uygulamanızda PDF ekli olarak açılır.'
              : 'WhatsApp bu kişinin sohbetinde PDF ekli açılır.',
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
        label: Text(email ? 'E-posta uygulamasında aç' : "WhatsApp'ta aç"),
        style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 13)),
      ),
    ]);
  }

  Widget _recipientTile(AppPalette p, int i) {
    final r = _recipients[i];
    final ok = _usable(r);
    final target = r.custom
        ? (_channel == _Channel.email ? 'E-posta adresi yaz' : 'Numara yaz')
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
                  color: r.tag == 'Teklifteki yetkili'
                      ? p.primaryTint
                      : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(r.tag!,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: r.tag == 'Teklifteki yetkili'
                            ? p.primaryInk
                            : p.ink2)),
              ),
          ]),
      subtitle: Text(
        ok
            ? target
            : (_channel == _Channel.email
                ? 'E-posta adresi kayıtlı değil'
                : 'Telefon kayıtlı değil'),
        style: TextStyle(fontSize: 12, color: p.ink3),
      ),
    );
  }
}
