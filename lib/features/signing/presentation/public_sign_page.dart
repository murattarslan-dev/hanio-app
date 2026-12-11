import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/contact_links.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../../l10n/l10n.dart';
import 'privacy_notice_view.dart';
import '../../documents/documents_module.dart';
import '../data/sign_document.dart';
import '../data/signing_repository.dart';
import '../logic/sign_error_contact.dart';
import '../logic/sign_token.dart';
import '../logic/brand_colors.dart';
import '../logic/offer_view.dart';
import '../logic/signing_status.dart';

/// Musterinin maildeki linkle actigi imza sayfasi (`www.hanio.app/imza/<token>`).
/// Oturum gerektirmez; kabugun ve giris yonlendirmesinin DISINDADIR.
class PublicSignPage extends StatefulWidget {
  const PublicSignPage({super.key, required this.token});
  final String token;

  @override
  State<PublicSignPage> createState() => _PublicSignPageState();
}

class _PublicSignPageState extends State<PublicSignPage> {
  final _repo = SigningRepository();
  final _pad = SignaturePadController();
  final _name = TextEditingController();
  final _title = TextEditingController();
  final _scroll = ScrollController();
  Map<String, dynamic>? _req;

  /// Opsiyonlu belgede gosterilen/imzalanacak opsiyon.
  String? _optionId;
  String? _error;

  /// Link bicimi bozuk (metin build'de yerellestirilir; _load initState'ten
  /// cagrildigi icin orada context.l10n okunamaz).
  bool _invalidLink = false;

  /// Iptal/suresi dolmus linkte gonderen firma bilgisi (API error.details).
  SignErrorContact? _contact;
  bool _loading = true;
  bool _busy = false;
  bool _acceptTerms = false;
  bool _acceptKvkk = false;
  String? _nameError;

  /// Sirketin belge sablonu rengi (PDF ve maillerle ayni).
  BrandColors _brand = BrandColors.of(0xFF0F766E);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pad.dispose();
    _name.dispose();
    _title.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Sunucu hata kodlarini musteri icin anlasilir metne cevirir.
  String _friendly(Object e) {
    if (e is DioException) {
      final body = e.response?.data;
      final err = body is Map ? body['error'] : null;
      final code = err is Map ? err['code'] : null;
      final l = context.l10n;
      switch (code) {
        case 'not_found':
          return l.signingPublicErrNotFound;
        case 'link_cancelled':
          return l.signingPublicErrCancelled;
        case 'link_expired':
          return l.signingPublicErrExpired;
        case 'sign_closed':
          return l.signingPublicErrClosed;
        case 'rate_limited':
          return l.signingPublicErrRateLimited;
      }
    }
    return apiErrorMessage(e);
  }

  Future<void> _load() async {
    if (_error != null) {
      setState(() {
        _error = null;
        _contact = null;
        _loading = true;
      });
    }
    if (!isValidSignToken(widget.token)) {
      setState(() {
        _invalidLink = true;
        _loading = false;
      });
      return;
    }
    try {
      final r = await _repo.publicGet(widget.token);
      final doc = SignDocument(r);
      final company = doc.company;
      // Opsiyonlu belge: imzaliysa secilen, degilse onerilen (yoksa ilk) opsiyon
      // gosterilir; musteri degistirebilir.
      String? pick;
      if (doc.options.isNotEmpty) {
        pick = doc.optionId.isNotEmpty
            ? doc.optionId
            : '${doc.options.firstWhere((o) => o['is_recommended'] == true, orElse: () => doc.options.first)['id']}';
      }
      if (mounted) {
        setState(() {
          _req = r;
          _optionId = pick;
          _brand =
              BrandColors.of(TemplateRepository.templateOf(company).accentArgb);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _friendly(e);
          _contact = e is DioException
              ? SignErrorContact.fromErrorBody(e.response?.data)
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _sign() async {
    final l = context.l10n;
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = l.signingPublicNameRequired);
      return _snack(l.signingPublicNameRequired);
    }
    if (!_acceptTerms || !_acceptKvkk) {
      return _snack(l.signingPublicAcceptBoth);
    }
    final png = await _pad.toPngDataUrl();
    if (png == null) return _snack(l.signingPublicSignRequired);
    setState(() => _busy = true);
    try {
      final r = await _repo.publicSign(widget.token,
          name: _name.text.trim(),
          title: _title.text.trim(),
          signature: png,
          optionId: _optionId);
      if (mounted) setState(() => _req = r);
      _toTop();
    } catch (e) {
      if (mounted) _snack(_friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    final reason = TextEditingController();
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.signingPublicDeclineTitle),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l.signingPublicDeclineMessage),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            maxLines: 3,
            decoration: InputDecoration(
                hintText: l.signingPublicDeclineReason,
                border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.commonCancelForm)),
          // Ret geri alinamaz: marka rengi yerine tehlike tonu.
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: ctx.palette.dangerBg,
                  foregroundColor: ctx.palette.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.signingPublicDeclineConfirm)),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final r = await _repo.publicDecline(widget.token, reason.text.trim());
      if (mounted) setState(() => _req = r);
      _toTop();
    } catch (e) {
      if (mounted) _snack(_friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Imza/ret sonrasi sonuc bandi en ustte: sayfayi basa al.
  void _toTop() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic);
    }
  }

  Future<void> _downloadPdf() async {
    setState(() => _busy = true);
    try {
      final doc = SignDocument(_req!, optionId: _optionId);
      await Printing.sharePdf(bytes: await doc.pdf(), filename: doc.fileName);
    } catch (e) {
      if (mounted) _snack(context.l10n.signingPublicPdfError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: _req == null
                      ? _errorView()
                      : Theme(
                          data: _brandTheme(Theme.of(context)),
                          child: _content(
                              SignDocument(_req!, optionId: _optionId))),
                ),
              ),
      ),
    );
  }

  /// Uygulama temasi butonlarda rengi sabitliyor; imza sayfasinda butonlar,
  /// onay kutulari ve odak sirketin belge sablonu renginde olsun.
  ThemeData _brandTheme(ThemeData t) {
    final b = _brand;
    return t.copyWith(
      colorScheme:
          t.colorScheme.copyWith(primary: b.accent, onPrimary: b.onAccent),
      filledButtonTheme: FilledButtonThemeData(
        style: (t.filledButtonTheme.style ?? const ButtonStyle()).copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.disabled)
                  ? b.accent.withValues(alpha: .4)
                  : b.accent),
          foregroundColor: WidgetStatePropertyAll(b.onAccent),
          iconColor: WidgetStatePropertyAll(b.onAccent),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: (t.textButtonTheme.style ?? const ButtonStyle()).copyWith(
          foregroundColor: WidgetStatePropertyAll(b.ink),
          iconColor: WidgetStatePropertyAll(b.ink),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: (t.outlinedButtonTheme.style ?? const ButtonStyle()).copyWith(
          foregroundColor: WidgetStatePropertyAll(b.ink),
          iconColor: WidgetStatePropertyAll(b.ink),
        ),
      ),
    );
  }

  Widget _errorView() {
    final p = context.palette;
    // Bicimi bozuk link tekrar denemeyle duzelmez; digerleri (ag, sunucu)
    // tekrar denenebilir.
    final retry = isValidSignToken(widget.token);
    return ListView(padding: const EdgeInsets.all(20), children: [
      _brandBar(''),
      const SizedBox(height: 40),
      Icon(Icons.link_off, size: 44, color: p.ink3),
      const SizedBox(height: 14),
      Text(
          _invalidLink
              ? context.l10n.signingPublicInvalidLink
              : (_error ?? context.l10n.signingPublicLoadError),
          textAlign: TextAlign.center,
          style: TextStyle(color: p.ink2, height: 1.5)),
      const SizedBox(height: 10),
      if (_contact != null) ...[
        const SizedBox(height: 8),
        _contactCard(_contact!),
      ] else
        Text(context.l10n.signingPublicErrorHelp,
            textAlign: TextAlign.center,
            style: context.type.label.copyWith(
                fontWeight: FontWeight.w400, color: p.ink3, height: 1.45)),
      if (retry) ...[
        const SizedBox(height: 18),
        Center(
          child: FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(context.l10n.commonRetry),
          ),
        ),
      ],
    ]);
  }

  /// Gonderen firma karti: ad, temsilci, dokunulabilir e-posta ve telefon.
  Widget _contactCard(SignErrorContact c) {
    final p = context.palette;
    final l = context.l10n;
    Widget action(IconData icon, String label, String tooltip,
            Future<bool> Function() open) =>
        Semantics(
          button: true,
          label: tooltip,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                var ok = false;
                try {
                  ok = await open();
                } catch (_) {
                  ok = false;
                }
                if (!ok && mounted) {
                  _snack(l.signingPublicAppOpenFailed(label));
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  Icon(icon, size: 18, color: _brand.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(label,
                        style: TextStyle(
                            color: _brand.ink,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline)),
                  ),
                ]),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.signingPublicContactTitle,
            style: context.type.label
                .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
        const SizedBox(height: 6),
        if (c.companyName.isNotEmpty)
          Text(c.companyName, style: context.type.title),
        if (c.senderLine.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(c.senderLine, style: TextStyle(color: p.ink2)),
          ),
        const SizedBox(height: 6),
        if (c.email.isNotEmpty)
          action(Icons.mail_outline, c.email, l.signingPublicWriteEmail,
              () => openMailto(c.email)),
        if (c.dialNumber.isNotEmpty)
          action(Icons.phone_outlined, c.companyPhone, l.signingPublicCall,
              () => launchUrl(Uri(scheme: 'tel', path: c.dialNumber))),
      ]),
    );
  }

  Widget _brandBar(String company, {String? logo}) {
    return Row(children: [
      if (logo != null && logo.isNotEmpty) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            color: context.palette.surface,
            width: 40,
            height: 40,
            child: Image.network(logo,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox()),
          ),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: Text(company,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.subtitle.copyWith(color: _brand.ink)),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: _brand.tint, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline, size: 13, color: _brand.ink),
          const SizedBox(width: 4),
          Text(context.l10n.signingPublicSecureBadge,
              style: context.type.caption
                  .copyWith(fontWeight: FontWeight.w800, color: _brand.ink)),
        ]),
      ),
    ]);
  }

  Widget _card(Widget child, {Color? color, Color? border}) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border ?? p.line),
        boxShadow: p.shadowSm,
      ),
      child: child,
    );
  }

  Widget _cap(String t) => Text(trUpper(t),
      style: context.type.caption
          .copyWith(fontWeight: FontWeight.w800, letterSpacing: .6));

  Widget _kv(String k, String v, {bool strong = false}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Dar ekranda sabit 150 px etiket degeri sikistirmasin.
        Flexible(
            flex: 2,
            child: Text(k, style: context.type.bodySm.copyWith(color: p.ink3))),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(v,
              textAlign: TextAlign.right,
              style: strong
                  ? context.type.title
                  : context.type.bodySm.copyWith(
                      fontWeight: FontWeight.w600, color: p.onSurface)),
        ),
      ]),
    );
  }

  Widget _content(SignDocument d) {
    final p = context.palette;
    final l = context.l10n;
    final r = _req!;
    final status = r['status'];
    final order = d.order;
    final cur = (order['currency'] ?? 'TRY').toString();
    final sender = (r['sender_name'] ?? '').toString();
    final senderTitle = (r['sender_title'] ?? '').toString();
    final contract = d.contract;
    final orderDate = dayText(order['order_date']);
    final hash = (r['document_hash'] ?? '').toString();
    final senderLabel =
        '$sender${senderTitle.isEmpty ? '' : ' ($senderTitle)'}';

    final children = <Widget>[
      _brandBar(d.companyName, logo: (d.company['logo_url'] ?? '').toString()),
      const SizedBox(height: 18),
      Text(
        switch (status) {
          'signed' => l.signingPublicSigned,
          'declined' => l.signingPublicDeclined,
          _ => contract == null
              ? l.signingPublicAwaitingOffer
              : l.signingPublicAwaitingOfferContract,
        },
        style: context.type.display.copyWith(letterSpacing: -.3),
      ),
      const SizedBox(height: 6),
      Text(
        contract == null
            ? l.signingPublicIntro(senderLabel, d.companyName, orderDate)
            : l.signingPublicIntroContract(
                senderLabel, d.companyName, orderDate, contract.name),
        style: context.type.body.copyWith(color: p.ink2, height: 1.45),
      ),
      const SizedBox(height: 16),
      if (status == 'signed') ...[_signedBanner(d), const SizedBox(height: 14)],
      if (status == 'declined') ...[
        _declinedBanner(),
        const SizedBox(height: 14)
      ],
      if (d.options.isNotEmpty) ...[
        _optionsCard(d, status == 'signed' || !signatureOpen(r)),
        const SizedBox(height: 12),
      ],
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cap(l.signingPublicOffer),
        const SizedBox(height: 8),
        if ((order['code'] ?? '').toString().isNotEmpty)
          _kv(l.signingPublicOfferNo, '${order['code']}'),
        _kv(l.signingPublicOfferDate, orderDate),
        if (cur != 'TRY' && (order['fx_rate_to_try'] as num? ?? 0) > 0)
          _kv(l.signingPublicCurrency,
              l.signingPublicCurrencyValue(cur, qty(order['fx_rate_to_try']))),
        _kv(l.signingPublicAmountInclVat,
            money(order['grand_total'], currency: cur),
            strong: true),
      ])),
      const SizedBox(height: 12),
      _partiesCard(d),
      const SizedBox(height: 12),
      _itemsCard(order, cur),
      if (paymentRows(order).isNotEmpty) ...[
        const SizedBox(height: 12),
        _paymentCard(order, cur)
      ],
      if (contract != null) ...[
        const SizedBox(height: 12),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cap(l.signingPublicContract),
          const SizedBox(height: 6),
          Text(contract.name,
              style: context.type.title.copyWith(color: _brand.ink)),
          const SizedBox(height: 8),
          Container(height: 2, color: _brand.accent),
          const SizedBox(height: 10),
          SelectableText(contract.body,
              style: context.type.bodySm
                  .copyWith(height: 1.6, color: p.onSurface)),
        ])),
      ],
      const SizedBox(height: 12),
      _senderSignatureCard(d),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : _downloadPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: Text(status == 'signed'
              ? l.signingPublicDownloadSigned
              : l.signingPublicDownload),
        ),
      ),
      if (signatureOpen(r)) ...[const SizedBox(height: 18), _signForm(d)],
      const SizedBox(height: 22),
      Text(
        (hash.isEmpty
                ? ''
                : l.signingPublicHash(
                    hash.length > 16 ? '${hash.substring(0, 16)}…' : hash)) +
            l.signingPublicFrozen,
        style: context.type.micro
            .copyWith(fontWeight: FontWeight.w400, height: 1.4),
      ),
    ];
    return ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
        children: children);
  }

  String _optionLabel(SignDocument d, Map<String, dynamic> o) {
    final label = '${o['label'] ?? ''}'.trim();
    return label.isNotEmpty
        ? label
        : String.fromCharCode(65 + d.options.indexOf(o).clamp(0, 25));
  }

  /// Opsiyonlu teklif: secenekler (toplam, odeme ozeti). Imza acikken musteri
  /// birini secer; asagidaki ayrintilar ve imza secilene aittir.
  Widget _optionsCard(SignDocument d, bool locked) {
    final p = context.palette;
    final l = context.l10n;
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _cap(locked && d.option != null
          ? l.signingPublicSignedOption(_optionLabel(d, d.option!))
          : l.signingPublicOptionsTitle(d.options.length)),
      if (!locked) ...[
        const SizedBox(height: 4),
        Text(l.signingPublicOptionsHint,
            style: context.type.bodySm.copyWith(color: p.ink2, height: 1.4)),
      ],
      const SizedBox(height: 10),
      for (final o in d.options) ...[
        Builder(builder: (_) {
          final id = '${o['id']}';
          final sel = id == _optionId;
          final ord = o['order'] is Map
              ? Map<String, dynamic>.from(o['order'] as Map)
              : const <String, dynamic>{};
          final insts = (ord['installments'] as List?)?.length ?? 0;
          final cur = (ord['currency'] ?? 'TRY').toString();
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: sel ? _brand.tint : p.surface,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                      color: sel ? _brand.accent : p.line,
                      width: sel ? 1.6 : 1)),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: locked ? null : () => setState(() => _optionId = id),
                child: Semantics(
                  selected: sel,
                  button: !locked,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        if (!locked) ...[
                          Icon(
                              sel
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 20,
                              color: sel ? _brand.ink : p.ink3),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(spacing: 6, runSpacing: 4, children: [
                                  Text(_optionLabel(d, o),
                                      style: context.type.title),
                                  if (o['is_recommended'] == true)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                          color: _brand.accent,
                                          borderRadius:
                                              BorderRadius.circular(999)),
                                      child: Text(
                                          l.signingPublicOptionRecommended,
                                          style: context.type.micro.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: _brand.onAccent)),
                                    ),
                                ]),
                                const SizedBox(height: 2),
                                Text(
                                    insts > 1
                                        ? l.signingPublicOptionInstallments(
                                            insts)
                                        : l.signingPublicOptionSinglePay,
                                    style: context.type.caption),
                              ]),
                        ),
                        const SizedBox(width: 8),
                        Text(money(ord['grand_total'], currency: cur),
                            style: context.type.title),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    ]));
  }

  /// Satici (firma) ve alici (musteri + yetkili) bilgileri.
  Widget _partiesCard(SignDocument d) {
    final p = context.palette;
    Widget party(String role, String name, List<String> lines) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cap(role),
            const SizedBox(height: 6),
            Text(name, style: context.type.title),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(line,
                    style: context.type.label
                        .copyWith(fontWeight: FontWeight.w400, height: 1.35)),
              ),
          ],
        );
    final seller = party(
        context.l10n.signingPublicSeller, d.companyName, partyLines(d.company));
    final buyer = party(
        context.l10n.signingPublicBuyer,
        (d.customer['name'] ?? '').toString(),
        partyLines(d.customer, contact: d.contact.isEmpty ? null : d.contact));
    return _card(LayoutBuilder(
      builder: (_, c) => c.maxWidth >= 520
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: seller),
              const SizedBox(width: 20),
              Expanded(child: buyer),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              seller,
              Divider(height: 24, color: p.line),
              buyer,
            ]),
    ));
  }

  Widget _itemsCard(Map<String, dynamic> order, String cur) {
    final p = context.palette;
    final l = context.l10n;
    final discount = offerDiscountTotal(order);
    final totals = orderSubtotals(order);
    final fx = (order['fx_rate_to_try'] as num?)?.toDouble() ?? 0;
    final lines = offerLines(order);
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _cap(l.signingPublicOfferDetail)),
        Text(l.signingPublicAmountsExclVat,
            style: context.type.micro.copyWith(fontWeight: FontWeight.w400)),
      ]),
      const SizedBox(height: 6),
      for (var i = 0; i < lines.length; i++) ...[
        if (i > 0) Divider(height: 1, color: p.line),
        _offerLine(p, lines[i]),
      ],
      Divider(height: 18, color: p.line),
      // subtotal satir ve genel iskonto dusulmus tutardir: satir iskontosu varsa
      // once brut, sonra iskonto; genel (fatura alti) iskonto ara toplamdan sonra.
      if (discount > 0) ...[
        _kv(l.signingPublicGross,
            money(totals.gross + discount, currency: cur)),
        _kv(l.signingPublicDiscount, '−${money(discount, currency: cur)}'),
      ],
      _kv(l.signingPublicSubtotal, money(totals.gross, currency: cur)),
      if (totals.discount > 0.00005) ...[
        _kv(l.signingPublicGeneralDiscount,
            '−${money(totals.discount, currency: cur)}'),
        _kv(l.signingPublicVatBase, money(totals.net, currency: cur)),
      ],
      _kv(l.signingPublicVat, money(order['tax_total'], currency: cur)),
      _kv(l.signingPublicGrandTotal, money(order['grand_total'], currency: cur),
          strong: true),
      if (cur != 'TRY' && fx > 0)
        _kv(l.signingPublicTryEquivalent,
            money(((order['grand_total'] as num?) ?? 0) * fx, currency: 'TRY')),
    ]));
  }

  Widget _offerLine(AppPalette p, OfferLine l) {
    Widget tag(String t, Color fg, Color bg) => Container(
          margin: const EdgeInsets.only(right: 6, top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
          child: Text(t,
              style: context.type.micro
                  .copyWith(fontWeight: FontWeight.w700, color: fg)),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.name,
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
            const SizedBox(height: 2),
            Text(l.detail, style: context.type.caption),
            if (l.discount.isNotEmpty || l.tax.isNotEmpty)
              Wrap(children: [
                if (l.discount.isNotEmpty)
                  tag(l.discount, _brand.ink, _brand.tint),
                if (l.tax.isNotEmpty) tag(l.tax, p.ink2, p.surfaceAlt),
              ]),
            for (final c in l.components)
              Padding(
                padding: const EdgeInsets.only(top: 3, left: 8),
                child: Text('• $c',
                    style: context.type.caption.copyWith(color: p.ink2)),
              ),
          ]),
        ),
        const SizedBox(width: 10),
        Text(l.total,
            style: context.type.bodySm
                .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
      ]),
    );
  }

  /// Odeme plani: taksit sirasi, vade tarihi, tutar.
  Widget _paymentCard(Map<String, dynamic> order, String cur) {
    final p = context.palette;
    final rows = paymentRows(order);
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cap(context.l10n.signingPublicPaymentPlan),
      const SizedBox(height: 6),
      for (var i = 0; i < rows.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: i == 0
              ? null
              : BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: _brand.tint, borderRadius: BorderRadius.circular(8)),
              child: Text('${i + 1}',
                  style: context.type.caption.copyWith(
                      fontWeight: FontWeight.w800, color: _brand.ink)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rows[i].label,
                        style: context.type.bodySm.copyWith(
                            fontWeight: FontWeight.w700, color: p.onSurface)),
                    Text(context.l10n.signingPublicDue(rows[i].due),
                        style: context.type.caption),
                  ]),
            ),
            Text(rows[i].amount,
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
          ]),
        ),
      Divider(height: 14, color: p.line),
      _kv(context.l10n.signingPublicTotal,
          money(order['grand_total'], currency: cur),
          strong: true),
    ]));
  }

  Widget _senderSignatureCard(SignDocument d) {
    final p = context.palette;
    final img = signatureBytes(_req!['sender_signature']);
    return _card(Row(children: [
      // Imza gorseli yoksa bos beyaz kutu gosterilmez.
      if (img != null) ...[
        Container(
          width: 130,
          height: 62,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            // Imza murekkebi koyu: zemin her temada beyaz (onPrimary).
            color: p.onPrimary,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.line2),
          ),
          child: Image.memory(img, fit: BoxFit.contain),
        ),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cap(context.l10n.signingPublicSignedForCompany),
          const SizedBox(height: 4),
          Text((_req!['sender_name'] ?? '').toString(),
              style: context.type.button),
          Text('${d.companyName} · ${trDateTime(_req!['sent_at'])}',
              style: context.type.caption),
        ]),
      ),
    ]));
  }

  Widget _signedBanner(SignDocument d) {
    final p = context.palette;
    final img = signatureBytes(_req!['signer_signature']);
    return _card(
      color: _brand.tint,
      border: _brand.accent.withValues(alpha: .35),
      Row(children: [
        Icon(Icons.verified, color: _brand.ink, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.signingPublicThanks,
                style: context.type.title.copyWith(color: _brand.ink)),
            const SizedBox(height: 2),
            Text(
                context.l10n.signingPublicSignedInfo(
                    '${_req!['signer_name'] ?? ''}',
                    trDateTime(_req!['signed_at'])),
                style: context.type.label
                    .copyWith(fontWeight: FontWeight.w400, height: 1.35)),
          ]),
        ),
        if (img != null)
          Container(
            width: 96,
            height: 46,
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                color: p.onPrimary, borderRadius: BorderRadius.circular(8)),
            child: Image.memory(img, fit: BoxFit.contain),
          ),
      ]),
    );
  }

  Widget _declinedBanner() {
    final p = context.palette;
    return _card(
      color: p.dangerBg,
      border: p.danger.withValues(alpha: .3),
      Text(context.l10n.signingPublicDeclinedInfo,
          style: context.type.bodySm.copyWith(color: p.onSurface, height: 1.4)),
    );
  }

  InputDecoration _dec(String label) {
    final p = context.palette;
    OutlineInputBorder b(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c));
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: p.surfaceAlt,
      isDense: true,
      enabledBorder: b(p.line2),
      border: b(p.line2),
      focusedBorder: b(_brand.accent),
    );
  }

  Widget _check(bool v, ValueChanged<bool> on, String text,
      {Widget? trailing}) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => on(!v),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox(
              value: v,
              onChanged: (x) => on(x ?? false),
              visualDensity: VisualDensity.compact),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text,
                        style: context.type.label.copyWith(
                            fontWeight: FontWeight.w400, height: 1.4)),
                    if (trailing != null) trailing,
                  ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _signForm(SignDocument d) {
    final p = context.palette;
    final l = context.l10n;
    return _card(
      border: _brand.accent.withValues(alpha: .45),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.signingPublicYourSignature, style: context.type.subtitle),
        const SizedBox(height: 4),
        Text(l.signingPublicSignHint,
            style: context.type.label
                .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
        const SizedBox(height: 14),
        TextField(
            controller: _name,
            decoration:
                _dec(l.signingPublicName).copyWith(errorText: _nameError),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
            textCapitalization: TextCapitalization.words),
        const SizedBox(height: 10),
        TextField(
            controller: _title,
            textInputAction: TextInputAction.done,
            decoration: _dec(l.signingPublicTitle)),
        const SizedBox(height: 14),
        SignaturePad(controller: _pad),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _pad.clear,
            icon: const Icon(Icons.refresh, size: 16),
            label: Text(l.signingPublicClear),
          ),
        ),
        _check(
            _acceptTerms,
            (v) => setState(() => _acceptTerms = v),
            d.contract == null
                ? l.signingPublicAcceptOffer
                : l.signingPublicAcceptOfferContract),
        // Aydinlatma (KVKK m.10) bir rıza degil bilgilendirmedir: veriler
        // sozlesme ve hakkin korunmasi hukuki sebebiyle islenir. Kutu yalniz
        // metnin okundugunu kayda gecirir; gosterilen metin imzaya dondurulur.
        _check(_acceptKvkk, (v) => setState(() => _acceptKvkk = v),
            l.signingPublicAcceptNotice,
            trailing: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showPrivacyNoticeSheet(
                    context, () => _repo.publicNotice(widget.token)),
                icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                label: Text(l.signingPublicReadNotice),
              ),
            )),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _sign,
          // Metin rengi dugmenin foregroundColor'indan gelir (textStyle).
          style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              textStyle: context.type.title),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.draw_outlined),
          label: Text(d.option == null
              ? l.signingPublicSignButton
              : l.signingPublicSignOption(_optionLabel(d, d.option!))),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _decline,
          child: Text(l.signingPublicDeclineTitle,
              style: TextStyle(color: p.danger)),
        ),
      ]),
    );
  }
}
