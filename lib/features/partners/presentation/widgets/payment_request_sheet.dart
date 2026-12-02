import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/contact_links.dart';
import '../../../../core/utils/format.dart';
import '../../data/partner_overdue.dart';
import '../../data/partner_repository.dart';
import '../../logic/payment_reminder.dart';
import '../../../../l10n/l10n.dart';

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

/// Alici secenegi. [custom]: "Başka biri" (elle giris). [sale]: siparisteki
/// yetkili, [company]: firmanin kendisi (etiketleri cizimde yerellesir).
class _Recipient {
  const _Recipient(
      {required this.name,
      this.tag,
      this.email = '',
      this.phone = '',
      this.custom = false,
      this.sale = false,
      this.company = false});
  final String name;
  final String? tag;
  final String email;
  final String phone;
  final bool custom;
  final bool sale;
  final bool company;

  /// Gorunen etiket (yoksa null).
  String? tagText(AppLocalizations l) => sale
      ? l.partnersRequestTagSale
      : company
          ? l.partnersRequestTagCompany
          : tag;

  String target(_Channel ch) => ch == _Channel.email ? email : phone;
}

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
    }).catchError((Object _) {
      // bilincli: sirket adi yalniz imza susu; mesaj elle duzenlenebilir.
    });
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
    _Recipient ofContact(Map c, {bool sale = false}) => _Recipient(
          name: _s(c['name']),
          sale: sale,
          tag: _s(c['title']).isEmpty ? null : _s(c['title']),
          email: _s(c['email']),
          phone: _s(c['phone']).isNotEmpty ? _s(c['phone']) : _s(c['phone2']),
        );
    Map<String, dynamic>? sale;
    for (final c in widget.contacts) {
      if (saleContactId != null && '${c['id']}' == saleContactId) sale = c;
    }
    if (sale != null) out.add(ofContact(sale, sale: true));
    for (final c in widget.contacts) {
      if (identical(c, sale)) continue;
      out.add(ofContact(c));
    }
    final cu = widget.partner;
    if (_s(cu['name']).isNotEmpty) {
      out.add(_Recipient(
        name: _s(cu['name']),
        company: true,
        email: _s(cu['email']),
        phone: _s(cu['whatsapp']).isNotEmpty
            ? _s(cu['whatsapp'])
            : _s(cu['phone']),
      ));
    }
    out.add(const _Recipient(name: '', custom: true));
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
      return _fail(context.l10n.partnersRequestInvalidEmail);
    }
    if (!email && whatsappNumber(to).length < 10) {
      return _fail(context.l10n.partnersRequestInvalidPhone);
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
            ? context.l10n.partnersRequestNoMailApp
            : context.l10n.partnersRequestWhatsappFailed);
      }
      nav.pop();
    } catch (_) {
      if (!mounted) return;
      _fail(context.l10n.partnersRequestOpenFailed);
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
          Text(context.l10n.partnersOverdueRequest,
              style: context.type.subtitle),
          const SizedBox(height: 3),
          Text(
              context.l10n.partnersRequestSummary(
                  o.title,
                  widget.installments.length,
                  money(totalOverdue, currency: o.currency)),
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
          const SizedBox(height: 14),
          _label(p, context.l10n.partnersRequestChannel),
          const SizedBox(height: 6),
          Row(children: [
            _channelCard(p, _Channel.whatsapp, Icons.chat_outlined,
                context.l10n.partnersInfoWhatsapp),
            const SizedBox(width: 10),
            _channelCard(p, _Channel.email, Icons.mail_outline,
                context.l10n.partnersInfoEmail),
          ]),
          const SizedBox(height: 14),
          _label(p, context.l10n.partnersRequestRecipient),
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
                labelText: email
                    ? context.l10n.partnersRequestEmailLabel
                    : context.l10n.partnersRequestPhoneLabel,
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
              decoration: InputDecoration(
                  isDense: true,
                  border: const OutlineInputBorder(),
                  labelText: context.l10n.partnersRequestSubject),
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
              labelText: context.l10n.partnersRequestMessage,
              helperText: email
                  ? context.l10n.partnersRequestMailHelper
                  : context.l10n.partnersRequestWhatsappHelper,
              suffixIcon: _edited
                  ? IconButton(
                      tooltip: context.l10n.partnersRequestResetTemplate,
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
                      style: context.type.bodySm.copyWith(color: p.danger)),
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
            label: Text(email
                ? context.l10n.partnersRequestOpenMail
                : context.l10n.partnersRequestOpenWhatsapp),
            style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13)),
          ),
        ]),
      ),
    );
  }

  Widget _label(AppPalette p, String text) => Text(text,
      style: context.type.caption
          .copyWith(fontWeight: FontWeight.w800, letterSpacing: .6));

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
                style: context.type.bodySm.copyWith(
                    fontWeight: FontWeight.w800,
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
        ? (email
            ? context.l10n.partnersRequestTypeEmail
            : context.l10n.partnersRequestTypeNumber)
        : r.target(_channel);
    final sale = r.sale;
    final tag = r.tagText(context.l10n);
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
            Text(r.custom ? context.l10n.partnersRequestSomeoneElse : r.name,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ok ? p.onSurface : p.ink3)),
            if (tag != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: sale ? p.primaryTint : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(tag,
                    style: context.type.micro.copyWith(
                        fontWeight: FontWeight.w800,
                        color: sale ? p.primaryInk : p.ink2)),
              ),
          ]),
      subtitle: Text(
        ok
            ? target
            : (email
                ? context.l10n.partnersRequestNoEmail
                : context.l10n.partnersRequestNoPhone),
        style: context.type.caption,
      ),
    );
  }
}
