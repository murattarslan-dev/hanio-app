import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/contact_links.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/signature_pad.dart';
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
  String? _error;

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
      switch (code) {
        case 'not_found':
          return 'Bu imza bağlantısı geçersiz. Bağlantıyı e-postadan eksiksiz açtığınızdan emin olun.';
        case 'link_cancelled':
          return 'Bu bağlantı gönderen firma tarafından iptal edildi. Teklif güncellenmiş olabilir; '
              'yeni bağlantı için firmayla iletişime geçin.';
        case 'link_expired':
          return 'Bu bağlantının süresi doldu. Yeni bağlantı için firmayla iletişime geçin.';
        case 'sign_closed':
          return 'Bu belge artık imzaya açık değil.';
        case 'rate_limited':
          return 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';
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
        _error = 'Bu bağlantı geçersiz.';
        _loading = false;
      });
      return;
    }
    try {
      final r = await _repo.publicGet(widget.token);
      final company = SignDocument(r).company;
      if (mounted) {
        setState(() {
          _req = r;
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
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'Adınızı ve soyadınızı yazın');
      return _snack('Adınızı ve soyadınızı yazın');
    }
    if (!_acceptTerms || !_acceptKvkk) {
      return _snack('Devam etmek için iki onay kutusunu da işaretleyin');
    }
    final png = await _pad.toPngDataUrl();
    if (png == null) return _snack('Lütfen imza alanına imzanızı atın');
    setState(() => _busy = true);
    try {
      final r = await _repo.publicSign(widget.token,
          name: _name.text.trim(), title: _title.text.trim(), signature: png);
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Teklifi reddet'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Teklif onaylanmayacak ve firmaya bilgi verilecek.'),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            maxLines: 3,
            decoration: const InputDecoration(
                hintText: 'Gerekçe (isteğe bağlı)',
                border: OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          // Ret geri alinamaz: marka rengi yerine tehlike tonu.
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: ctx.palette.dangerBg,
                  foregroundColor: ctx.palette.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reddet')),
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
      final doc = SignDocument(_req!);
      await Printing.sharePdf(bytes: await doc.pdf(), filename: doc.fileName);
    } catch (e) {
      if (mounted) _snack('PDF oluşturulamadı');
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
                          child: _content(SignDocument(_req!))),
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
      Text(_error ?? 'Belge yüklenemedi',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.ink2, height: 1.5)),
      const SizedBox(height: 10),
      if (_contact != null) ...[
        const SizedBox(height: 8),
        _contactCard(_contact!),
      ] else
        Text(
            'Sorun sürerse teklifi gönderen firmayla, size gelen e-postayı yanıtlayarak iletişime geçebilirsiniz.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: p.ink3, height: 1.45)),
      if (retry) ...[
        const SizedBox(height: 18),
        Center(
          child: FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Tekrar dene'),
          ),
        ),
      ],
    ]);
  }

  /// Gonderen firma karti: ad, temsilci, dokunulabilir e-posta ve telefon.
  Widget _contactCard(SignErrorContact c) {
    final p = context.palette;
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
                if (!ok && mounted) _snack('Uygulama açılamadı: $label');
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
        Text('Yeni bağlantı için iletişime geçin',
            style: TextStyle(fontSize: 12.5, color: p.ink3)),
        const SizedBox(height: 6),
        if (c.companyName.isNotEmpty)
          Text(c.companyName,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
        if (c.senderLine.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(c.senderLine, style: TextStyle(color: p.ink2)),
          ),
        const SizedBox(height: 6),
        if (c.email.isNotEmpty)
          action(Icons.mail_outline, c.email, 'E-posta yaz',
              () => openMailto(c.email)),
        if (c.dialNumber.isNotEmpty)
          action(Icons.phone_outlined, c.companyPhone, 'Ara',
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
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: _brand.ink)),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: _brand.tint, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline, size: 13, color: _brand.ink),
          const SizedBox(width: 4),
          Text('Güvenli imza · hanio',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: _brand.ink)),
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
      style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: .6,
          color: context.palette.ink3));

  Widget _kv(String k, String v, {bool strong = false}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Dar ekranda sabit 150 px etiket degeri sikistirmasin.
        Flexible(
            flex: 2,
            child: Text(k, style: TextStyle(fontSize: 13, color: p.ink3))),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(v,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: strong ? 16 : 13.5,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                  color: p.onSurface)),
        ),
      ]),
    );
  }

  Widget _content(SignDocument d) {
    final p = context.palette;
    final r = _req!;
    final status = r['status'];
    final order = d.order;
    final cur = (order['currency'] ?? 'TRY').toString();
    final sender = (r['sender_name'] ?? '').toString();
    final senderTitle = (r['sender_title'] ?? '').toString();
    final contract = d.contract;
    final orderDate = dayText(order['order_date']);
    final hash = (r['document_hash'] ?? '').toString();

    final children = <Widget>[
      _brandBar(d.companyName, logo: (d.company['logo_url'] ?? '').toString()),
      const SizedBox(height: 18),
      Text(
        switch (status) {
          'signed' => 'Belge imzalandı',
          'declined' => 'Teklifi reddettiniz',
          _ => contract == null
              ? 'Teklif imzanızı bekliyor'
              : 'Teklif ve sözleşme imzanızı bekliyor',
        },
        style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -.3,
            color: p.onSurface),
      ),
      const SizedBox(height: 6),
      Text(
        '$sender${senderTitle.isEmpty ? '' : ' ($senderTitle)'} · ${d.companyName}, $orderDate tarihli '
        '${contract == null ? 'teklifi' : 'teklifi ve ekindeki sözleşmeyi (${contract.name})'} imzanıza sundu.',
        style: TextStyle(fontSize: 14, color: p.ink2, height: 1.45),
      ),
      const SizedBox(height: 16),
      if (status == 'signed') ...[_signedBanner(d), const SizedBox(height: 14)],
      if (status == 'declined') ...[
        _declinedBanner(),
        const SizedBox(height: 14)
      ],
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cap('Teklif'),
        const SizedBox(height: 8),
        if ((order['code'] ?? '').toString().isNotEmpty)
          _kv('Teklif no', '${order['code']}'),
        _kv('Teklif tarihi', orderDate),
        if (cur != 'TRY' && (order['fx_rate_to_try'] as num? ?? 0) > 0)
          _kv('Para birimi', '$cur · kur ${qty(order['fx_rate_to_try'])}'),
        _kv('Tutar (KDV dahil)', money(order['grand_total'], currency: cur),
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
          _cap('Sözleşme'),
          const SizedBox(height: 6),
          Text(contract.name,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _brand.ink)),
          const SizedBox(height: 8),
          Container(height: 2, color: _brand.accent),
          const SizedBox(height: 10),
          SelectableText(contract.body,
              style:
                  TextStyle(fontSize: 13.5, height: 1.6, color: p.onSurface)),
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
              ? 'İmzalı PDF\'i indir'
              : 'Belgeyi PDF olarak indir'),
        ),
      ),
      if (signatureOpen(r)) ...[const SizedBox(height: 18), _signForm(d)],
      const SizedBox(height: 22),
      Text(
        '${hash.isEmpty ? '' : 'Belge parmak izi (SHA-256): ${hash.length > 16 ? '${hash.substring(0, 16)}…' : hash} · '}'
        'Bu sayfadaki belge gönderildiği anki haliyle sabitlenmiştir.',
        style: TextStyle(fontSize: 11, color: p.ink3, height: 1.4),
      ),
    ];
    return ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
        children: children);
  }

  /// Satici (firma) ve alici (musteri + yetkili) bilgileri.
  Widget _partiesCard(SignDocument d) {
    final p = context.palette;
    Widget party(String role, String name, List<String> lines) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cap(role),
            const SizedBox(height: 6),
            Text(name,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(l,
                    style:
                        TextStyle(fontSize: 12.5, color: p.ink2, height: 1.35)),
              ),
          ],
        );
    final seller = party('Satıcı', d.companyName, partyLines(d.company));
    final buyer = party('Alıcı', (d.customer['name'] ?? '').toString(),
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
    final discount = offerDiscountTotal(order);
    final fx = (order['fx_rate_to_try'] as num?)?.toDouble() ?? 0;
    final lines = offerLines(order);
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _cap('Teklif detayı')),
        Text('Tutarlar KDV hariç',
            style: TextStyle(fontSize: 11, color: p.ink3)),
      ]),
      const SizedBox(height: 6),
      for (var i = 0; i < lines.length; i++) ...[
        if (i > 0) Divider(height: 1, color: p.line),
        _offerLine(p, lines[i]),
      ],
      Divider(height: 18, color: p.line),
      // subtotal iskonto dusulmus tutardir: iskonto varsa once brut, sonra iskonto.
      if (discount > 0) ...[
        _kv(
            'Brüt toplam',
            money(((order['subtotal'] as num?) ?? 0) + discount,
                currency: cur)),
        _kv('İskonto', '−${money(discount, currency: cur)}'),
      ],
      _kv('Ara toplam', money(order['subtotal'], currency: cur)),
      _kv('KDV', money(order['tax_total'], currency: cur)),
      _kv('Genel toplam', money(order['grand_total'], currency: cur),
          strong: true),
      if (cur != 'TRY' && fx > 0)
        _kv('TRY karşılığı',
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
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.name,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
            const SizedBox(height: 2),
            Text(l.detail, style: TextStyle(fontSize: 12, color: p.ink3)),
            if (l.discount.isNotEmpty || l.tax.isNotEmpty)
              Wrap(children: [
                if (l.discount.isNotEmpty)
                  tag(l.discount, _brand.ink, _brand.tint),
                if (l.tax.isNotEmpty) tag(l.tax, p.ink2, p.surfaceAlt),
              ]),
            for (final c in l.components)
              Padding(
                padding: const EdgeInsets.only(top: 3, left: 8),
                child:
                    Text('• $c', style: TextStyle(fontSize: 12, color: p.ink2)),
              ),
          ]),
        ),
        const SizedBox(width: 10),
        Text(l.total,
            style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.onSurface)),
      ]),
    );
  }

  /// Odeme plani: taksit sirasi, vade tarihi, tutar.
  Widget _paymentCard(Map<String, dynamic> order, String cur) {
    final p = context.palette;
    final rows = paymentRows(order);
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cap('Ödeme planı'),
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
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _brand.ink)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rows[i].label,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.onSurface)),
                    Text('Vade: ${rows[i].due}',
                        style: TextStyle(fontSize: 12, color: p.ink3)),
                  ]),
            ),
            Text(rows[i].amount,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
          ]),
        ),
      Divider(height: 14, color: p.line),
      _kv('Toplam', money(order['grand_total'], currency: cur), strong: true),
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
          _cap('Firma adına imzalandı'),
          const SizedBox(height: 4),
          Text((_req!['sender_name'] ?? '').toString(),
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          Text('${d.companyName} · ${trDateTime(_req!['sent_at'])}',
              style: TextStyle(fontSize: 12, color: p.ink3)),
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
            Text('Teşekkürler, teklif onaylandı',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _brand.ink)),
            const SizedBox(height: 2),
            Text(
                '${_req!['signer_name'] ?? ''} · ${trDateTime(_req!['signed_at'])}. İmzalı belge e-postanıza da gönderildi.',
                style: TextStyle(fontSize: 12.5, color: p.ink2, height: 1.35)),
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
      Text(
          'Teklifi reddettiniz; firmaya bilgi verildi. Fikriniz değişirse firmadan yeni bağlantı isteyebilirsiniz.',
          style: TextStyle(fontSize: 13, color: p.onSurface, height: 1.4)),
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
    final p = context.palette;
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
                        style: TextStyle(
                            fontSize: 12.8, color: p.ink2, height: 1.4)),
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
    return _card(
      border: _brand.accent.withValues(alpha: .45),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('İmzanız',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: p.onSurface)),
        const SizedBox(height: 4),
        Text(
            'Belgeyi okuduktan sonra bilgilerinizi girin ve aşağıdaki alana parmağınızla imzalayın.',
            style: TextStyle(fontSize: 12.5, color: p.ink3)),
        const SizedBox(height: 14),
        TextField(
            controller: _name,
            decoration: _dec('Ad Soyad *').copyWith(errorText: _nameError),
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
            decoration: _dec('Unvan (isteğe bağlı)')),
        const SizedBox(height: 14),
        SignaturePad(controller: _pad),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _pad.clear,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Temizle'),
          ),
        ),
        _check(
            _acceptTerms,
            (v) => setState(() => _acceptTerms = v),
            d.contract == null
                ? 'Teklifi okudum, şartlarını kabul ediyorum.'
                : 'Teklifi ve sözleşme metnini okudum, şartlarını kabul ediyorum.'),
        // Aydinlatma (KVKK m.10) bir rıza degil bilgilendirmedir: veriler
        // sozlesme ve hakkin korunmasi hukuki sebebiyle islenir. Kutu yalniz
        // metnin okundugunu kayda gecirir; gosterilen metin imzaya dondurulur.
        _check(_acceptKvkk, (v) => setState(() => _acceptKvkk = v),
            'Kişisel verilerimin işlenmesine ilişkin aydınlatma metnini okudum.',
            trailing: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showPrivacyNoticeSheet(
                    context, () => _repo.publicNotice(widget.token)),
                icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                label: const Text('Aydınlatma metnini oku'),
              ),
            )),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _sign,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.draw_outlined),
          label: const Text('İmzala ve onayla',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _decline,
          child: Text('Teklifi reddet', style: TextStyle(color: p.danger)),
        ),
      ]),
    );
  }
}
