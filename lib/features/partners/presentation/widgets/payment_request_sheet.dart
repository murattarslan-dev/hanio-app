import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/contact_links.dart';
import '../../../../core/utils/format.dart';
import '../../data/partner_overdue.dart';
import '../../data/partner_repository.dart';
import '../../logic/payment_reminder.dart';

/// "Ödeme iste": bir siparisin gecikmis taksitleri icin hatirlatma gonderir.
/// Alicilar: siparisteki yetkili kisi one cikar, sonra partnerin diger
/// baglantilari, firma ve elle girilen biri. Satis + odeme bilgilerini iceren
/// sablon ([paymentReminderText]) duzenlenebilir; WhatsApp sohbeti ya da
/// cihazdaki e-posta uygulamasi alici ve mesaj dolu acilir. Sunucuya gitmez.
Future<void> showPaymentRequestSheet(
  BuildContext context, {
  required Map<String, dynamic> partner,
  required List<Map<String, dynamic>> contacts,
  required List<PartnerOverdueInstallment> installments,
  String senderName = '',
}) {
  assert(installments.isNotEmpty);
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _PaymentRequestSheet(
      partner: partner,
      contacts: contacts,
      installments: installments,
      senderName: senderName,
    ),
  );
}

enum _Channel { whatsapp, email }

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

const _saleTag = 'Satıştaki yetkili';

class _PaymentRequestSheet extends StatefulWidget {
  const _PaymentRequestSheet({
    required this.partner,
    required this.contacts,
    required this.installments,
    required this.senderName,
  });

  final Map<String, dynamic> partner;
  final List<Map<String, dynamic>> contacts;
  final List<PartnerOverdueInstallment> installments;
  final String senderName;

  @override
  State<_PaymentRequestSheet> createState() => _PaymentRequestSheetState();
}

class _PaymentRequestSheetState extends State<_PaymentRequestSheet> {
  final _customC = TextEditingController();
  final _subjectC = TextEditingController();
  final _messageC = TextEditingController();

  late final List<_Recipient> _recipients = _buildRecipients();
  _Channel _channel = _Channel.whatsapp;
  int _selected = 0;
  String _companyName = '';
  bool _sending = false;

  /// Kullanici mesaji elle degistirdiyse alici/kanal degisince ezilmez.
  bool _edited = false;

  static String _s(dynamic v) => (v ?? '').toString().trim();

  @override
  void initState() {
    super.initState();
    _channel = _recipients.any((r) => !r.custom && r.phone.isNotEmpty)
        ? _Channel.whatsapp
        : _Channel.email;
    _selectFirstUsable();
    _fill();
    // Imza icin sirket adi: alinamazsa imza yalniz temsilci adiyla kalir.
    PartnerRepository().company().then((c) {
      if (!mounted) return;
      setState(() {
        _companyName = _s(c['name']);
        if (!_edited) _fill();
      });
    }).catchError((Object _) {});
  }

  @override
  void dispose() {
    _customC.dispose();
    _subjectC.dispose();
    _messageC.dispose();
    super.dispose();
  }

  /// Siparisteki yetkili en ustte; sonra diger baglantilar, firma, "Başka biri".
  List<_Recipient> _buildRecipients() {
    final out = <_Recipient>[];
    final saleContactId = widget.installments.first.contactId;
    _Recipient ofContact(Map c, String? tag) => _Recipient(
          name: _s(c['name']),
          tag: tag ?? (_s(c['title']).isEmpty ? null : _s(c['title'])),
          email: _s(c['email']),
          phone: _s(c['phone']).isNotEmpty ? _s(c['phone']) : _s(c['phone2']),
        );
    Map<String, dynamic>? sale;
    for (final c in widget.contacts) {
      if (saleContactId != null && '${c['id']}' == saleContactId) sale = c;
    }
    if (sale != null) out.add(ofContact(sale, _saleTag));
    for (final c in widget.contacts) {
      if (identical(c, sale)) continue;
      out.add(ofContact(c, null));
    }
    final cu = widget.partner;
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

  bool _usable(_Recipient r) => r.custom || r.target(_channel).isNotEmpty;

  String get _target =>
      _recipient.custom ? _customC.text.trim() : _recipient.target(_channel);

  void _selectFirstUsable() {
    final i = _recipients.indexWhere(_usable);
    _selected = i < 0 ? _recipients.length - 1 : i;
  }

  void _pickChannel(_Channel ch) {
    if (ch == _channel) return;
    setState(() {
      _error = null;
      _channel = ch;
      if (!_usable(_recipient)) _selectFirstUsable();
      if (!_edited) _fill();
    });
  }

  void _pickRecipient(int i) => setState(() {
        _error = null;
        _selected = i;
        if (!_edited) _fill();
      });

  PaymentReminderInput get _input => PaymentReminderInput(
        partnerName: _s(widget.partner['name']),
        recipientName: _recipient.custom ? '' : _recipient.name,
        installments: widget.installments,
        senderName: widget.senderName,
        companyName: _companyName,
      );

  /// Sablonu doldurur (alici adiyla); kullanici duzenleyebilir.
  void _fill() {
    final i = _input;
    _subjectC.text = paymentReminderSubject(i);
    _messageC.text = paymentReminderText(i);
  }

  /// Gonderim hatasi: SnackBar sheet'in arkasinda kalacagi icin sheet icinde
  /// gonder dugmesinin ustunde gosterilir.
  String? _error;

  void _fail(String m) => setState(() {
        _sending = false;
        _error = m;
      });

  Future<void> _send() async {
    final to = _target;
    final email = _channel == _Channel.email;
    if (email && !emailPattern.hasMatch(to)) {
      return _fail('Geçerli bir e-posta adresi gir');
    }
    if (!email && whatsappNumber(to).length < 10) {
      return _fail('Geçerli bir telefon numarası gir');
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      final text = _messageC.text.trim();
      final opened = email
          ? await openMailto(to, subject: _subjectC.text.trim(), body: text)
          : await openWhatsAppChat(to, text);
      if (!mounted) return;
      if (!opened) {
        return _fail(email
            ? 'Cihazda e-posta uygulaması bulunamadı'
            : 'WhatsApp açılamadı');
      }
      nav.pop();
    } catch (_) {
      if (!mounted) return;
      _fail('Mesaj uygulaması açılamadı');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final o = widget.installments.first;
    final email = _channel == _Channel.email;
    final totalOverdue =
        widget.installments.fold<double>(0, (a, b) => a + b.remaining);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Ödeme iste',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          const SizedBox(height: 3),
          Text(
              '${o.title} · ${widget.installments.length} gecikmiş taksit · '
              '${money(totalOverdue, currency: o.currency)}',
              style: TextStyle(fontSize: 12.5, color: p.ink3)),
          const SizedBox(height: 14),
          _label(p, 'KANAL'),
          const SizedBox(height: 6),
          Row(children: [
            _channelCard(p, _Channel.whatsapp, Icons.chat_outlined, 'WhatsApp'),
            const SizedBox(width: 10),
            _channelCard(p, _Channel.email, Icons.mail_outline, 'E-posta'),
          ]),
          const SizedBox(height: 14),
          _label(p, 'KİME'),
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
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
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
              onChanged: (_) {
                if (!_edited) setState(() => _edited = true);
              },
              decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                  labelText: 'Konu'),
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _messageC,
            minLines: 6,
            maxLines: 16,
            onChanged: (_) {
              if (!_edited) setState(() => _edited = true);
            },
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: 'Mesaj',
              helperText: email
                  ? 'E-posta uygulamanızda alıcı ve mesaj dolu açılır.'
                  : 'WhatsApp bu kişinin sohbetinde mesaj dolu açılır.',
              suffixIcon: _edited
                  ? IconButton(
                      tooltip: 'Şablona dön',
                      icon: const Icon(Icons.restart_alt),
                      onPressed: () => setState(() {
                            _edited = false;
                            _fill();
                          }))
                  : null,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: p.dangerBg, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Icon(Icons.error_outline, size: 18, color: p.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_error!,
                      style: TextStyle(fontSize: 13, color: p.danger)),
                ),
              ]),
            ),
          ],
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
        ]),
      ),
    );
  }

  Widget _label(AppPalette p, String text) => Text(text,
      style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: .6,
          color: p.ink3));

  Widget _channelCard(AppPalette p, _Channel ch, IconData icon, String title) {
    final on = _channel == ch;
    return Expanded(
      child: InkWell(
        onTap: _sending ? null : () => _pickChannel(ch),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: on ? p.primaryTint : p.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: on ? p.primaryInk : p.ink2),
            const SizedBox(width: 8),
            Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: on ? p.primaryInk : p.onSurface)),
          ]),
        ),
      ),
    );
  }

  Widget _recipientTile(AppPalette p, int i) {
    final r = _recipients[i];
    final ok = _usable(r);
    final email = _channel == _Channel.email;
    final target = r.custom
        ? (email ? 'E-posta adresi yaz' : 'Numara yaz')
        : r.target(_channel);
    final sale = r.tag == _saleTag;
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
                  color: sale ? p.primaryTint : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(r.tag!,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: sale ? p.primaryInk : p.ink2)),
              ),
          ]),
      subtitle: Text(
        ok
            ? target
            : (email
                ? 'E-posta adresi kayıtlı değil'
                : 'Telefon kayıtlı değil'),
        style: TextStyle(fontSize: 12, color: p.ink3),
      ),
    );
  }
}
