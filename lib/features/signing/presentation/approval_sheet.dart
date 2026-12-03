import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../../l10n/l10n.dart';
import '../data/sign_document.dart';
import '../data/signing_repository.dart';
import '../logic/signing_status.dart';

/// Imza durumunda degisiklik oldugunda artar; durum karti dinleyip yenilenir.
final signingRevision = ValueNotifier<int>(0);

/// "Alisverisi Onayla": satis teklifi yalniz imzayla onaylanir. Iki yol:
///   - Uzaktan imza linki (musteriye mail; firma adina gonderenin imzasi eklenir)
///   - PDF cikar (islak imza; imzali hali yuklenince onaylanir)
/// Donus: bir talep olusturulduysa true.
Future<bool?> showApprovalSheet(
  BuildContext context, {
  required Map<String, dynamic> order,
  Map<String, dynamic>? contact,
  String customerName = '',
}) {
  return showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _ApprovalSheet(
        order: order, contact: contact, customerName: customerName),
  );
}

class _ApprovalSheet extends StatefulWidget {
  const _ApprovalSheet(
      {required this.order, this.contact, required this.customerName});
  final Map<String, dynamic> order;
  final Map<String, dynamic>? contact;
  final String customerName;

  @override
  State<_ApprovalSheet> createState() => _ApprovalSheetState();
}

enum _Step { choose, link, pdf }

class _ApprovalSheetState extends State<_ApprovalSheet> {
  final _repo = SigningRepository();
  final _email = TextEditingController();
  final _name = TextEditingController();
  _Step _step = _Step.choose;
  String? _signature;
  Map<String, dynamic>? _open; // acik (yanitlanmamis) onceki talep
  bool _loadingLink = false;
  bool _busy = false;

  /// Panel ici hata (SnackBar panelin arkasinda kalir).
  String? _error;
  String? _emailError;

  /// PDF yolu: olusturulan talep. PDF uretimi/paylasim basarisiz olursa talep
  /// yeniden acilmaz, ayni (dondurulmus) belgeden tekrar uretilir.
  Map<String, dynamic>? _pdfReq;

  String get _orderId => '${widget.order['id']}';

  /// Opsiyonlu teklif: gonderilecek opsiyon (varsayilan: onerilen, yoksa ilk).
  late final List<Map<String, dynamic>> _options = () {
    final raw = widget.order['options'];
    final list = [
      if (raw is List)
        for (final o in raw)
          if (o is Map) Map<String, dynamic>.from(o),
    ]..sort((a, b) => ((a['sort_order'] ?? 0) as num)
        .compareTo((b['sort_order'] ?? 0) as num));
    return list.length > 1 ? list : <Map<String, dynamic>>[];
  }();

  /// Musteriye sunulacak opsiyonlar (varsayilan: hepsi). Birden fazlaysa
  /// musteri imza sayfasinda birini secer; islak imzada tek opsiyon gider.
  late final Set<String> _picked = {for (final o in _options) '${o['id']}'};

  /// Teklif sirasiyla secili opsiyonlar (opsiyonsuz teklifte null).
  List<String>? get _optionIds => _options.isEmpty
      ? null
      : [
          for (final o in _options)
            if (_picked.contains('${o['id']}')) '${o['id']}'
        ];

  void _toggleOption(String id) => setState(() {
        if (_picked.contains(id)) {
          // En az bir opsiyon gider.
          if (_picked.length > 1) _picked.remove(id);
        } else {
          _picked.add(id);
        }
      });

  @override
  void initState() {
    super.initState();
    _repo.requests(_orderId).then((rows) {
      final cur = currentSignatureRequest(rows);
      if (mounted && signatureOpen(cur)) setState(() => _open = cur);
    }).catchError((Object _) {
      // Uyari kutusu istege bagli; yeni gonderim yine calisir.
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Panel icinde, eylem dugmesinin ustunde hata kutusu.
  Widget _errorBox() {
    final p = context.palette;
    if (_error == null) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('approval-error'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, size: 18, color: p.danger),
        const SizedBox(width: 8),
        Expanded(
            child: Text(_error!,
                style: context.type.label.copyWith(
                    fontWeight: FontWeight.w400,
                    color: p.danger,
                    height: 1.4))),
      ]),
    );
  }

  Future<void> _openLink() async {
    setState(() {
      _step = _Step.link;
      _loadingLink = true;
    });
    // Alici: teklifteki yetkili kisi, yoksa partnerin kendi e-postasi.
    final c = widget.contact ?? const {};
    _name.text = (c['name'] ?? '').toString();
    _email.text = (c['email'] ?? '').toString();
    try {
      final sig = await _repo.mySignature();
      if (_email.text.isEmpty || _name.text.isEmpty) {
        final cust = await _repo.customer('${widget.order['customer_id']}');
        if (_email.text.isEmpty) _email.text = (cust['email'] ?? '').toString();
        if (_name.text.isEmpty) {
          _name.text = (cust['name'] ?? widget.customerName).toString();
        }
      }
      if (mounted) setState(() => _signature = sig);
    } catch (e) {
      // Alanlar elle doldurulabilir; ama kayitli imza yokmus gibi
      // gorunmesin diye hata sheet icinde gosterilir.
      if (mounted) {
        setState(() => _error =
            context.l10n.signingApprovalSignatureLoadError(apiErrorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _loadingLink = false);
    }
  }

  Future<void> _drawSignature() async {
    final png = await showSignaturePadSheet(context,
        title: context.l10n.signingApprovalPadTitle,
        subtitle: context.l10n.signingApprovalPadSubtitle);
    if (png == null) return;
    try {
      await _repo.saveMySignature(png);
      if (mounted) {
        setState(() {
          _signature = png;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    }
  }

  Future<void> _sendLink() async {
    final email = _email.text.trim();
    final emailErr = emailText(email, required: true);
    setState(() {
      _emailError = emailErr;
      _error =
          _signature == null ? context.l10n.signingApprovalSignFirst : null;
    });
    if (_signature == null || emailErr != null) return;
    setState(() => _busy = true);
    try {
      await _repo.create(_orderId,
          method: 'link',
          email: email,
          name: _name.text,
          optionIds: _optionIds);
      signingRevision.value++;
      if (!mounted) return;
      // Panel kapaninca context gecersiz olur: messenger once alinir.
      final messenger = ScaffoldMessenger.of(context);
      final msg = context.l10n.signingApprovalLinkSent(email);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Talep (belge sunucuda dondurulur) PDF'ten once acilmak zorunda: PDF
  /// talepteki belgeden uretilir. Uretim/paylasim basarisizsa talep kalir;
  /// tekrar denemede yeni talep acilmaz, ayni belgeden PDF uretilir.
  Future<void> _makePdf() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var req = _pdfReq;
      if (req == null) {
        req =
            await _repo.create(_orderId, method: 'pdf', optionIds: _optionIds);
        _pdfReq = req;
        signingRevision.value++;
      }
      final doc = SignDocument(req);
      final bytes = await doc.pdf();
      await Printing.sharePdf(bytes: bytes, filename: doc.fileName);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = _pdfReq == null
            ? apiErrorMessage(e)
            : context.l10n.signingApprovalPdfFailed(apiErrorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: switch (_step) {
          _Step.choose => _choose(),
          _Step.link => _link(),
          _Step.pdf => _pdf(),
        },
      ),
    );
  }

  Widget _title(String t, String sub) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t, style: context.type.subtitle),
      const SizedBox(height: 4),
      Text(sub,
          style: context.type.label.copyWith(
              fontWeight: FontWeight.w400, color: p.ink3, height: 1.35)),
      const SizedBox(height: 16),
    ]);
  }

  Widget _choose() {
    final p = context.palette;
    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(l.signingApprovalTitle, l.signingApprovalSubtitle),
      if (_open != null) ...[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: p.accentBg, borderRadius: BorderRadius.circular(12)),
          child: Text(
            _open!['method'] == 'link'
                ? l.signingApprovalOpenLink(
                    '${_open!['recipient_email'] ?? ''}')
                : l.signingApprovalOpenPdf,
            style: context.type.label.copyWith(
                fontWeight: FontWeight.w400, color: p.accentInk, height: 1.4),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (_options.isNotEmpty) ...[
        _optionPicker(),
        const SizedBox(height: 14),
      ],
      _option(
        icon: Icons.forward_to_inbox_outlined,
        title: l.signingApprovalLinkOption,
        badge: l.signingApprovalRecommended,
        sub: l.signingApprovalLinkOptionSub,
        onTap: _openLink,
      ),
      const SizedBox(height: 10),
      _option(
        icon: Icons.picture_as_pdf_outlined,
        title: l.signingApprovalPdfOption,
        // Kagit belgede secim yapilamaz: islak imzada tek opsiyon gider.
        sub: _picked.length > 1
            ? l.ordersOptionsWetSingle
            : l.signingApprovalPdfOptionSub,
        onTap:
            _picked.length > 1 ? null : () => setState(() => _step = _Step.pdf),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Icon(Icons.eco_outlined, size: 16, color: p.primaryInk),
        const SizedBox(width: 6),
        Expanded(
          child: Text(l.signingApprovalPaperless, style: context.type.caption),
        ),
      ]),
    ]);
  }

  /// Opsiyonlu teklif: musteriye sunulacak opsiyonlar (en az bir).
  Widget _optionPicker() {
    final p = context.palette;
    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.ordersOptionsPickToSend,
          style: context.type.label.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(l.ordersOptionsPickHint, style: context.type.caption),
      const SizedBox(height: 8),
      for (var i = 0; i < _options.length; i++) ...[
        Builder(builder: (_) {
          final o = _options[i];
          final id = '${o['id']}';
          final sel = _picked.contains(id);
          final label = '${o['label'] ?? ''}'.trim().isEmpty
              ? String.fromCharCode(65 + i)
              : '${o['label']}';
          return Material(
            color: sel ? p.primaryTint : p.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: sel ? p.primary : p.line2)),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _toggleOption(id),
              child: Semantics(
                checked: sel,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(children: [
                      Icon(
                          sel ? Icons.check_box : Icons.check_box_outline_blank,
                          size: 20,
                          color: sel ? p.primary : p.ink3),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(label,
                            style: context.type.body
                                .copyWith(fontWeight: FontWeight.w700)),
                      ),
                      if (o['is_recommended'] == true) ...[
                        Text(l.ordersOptionsRecommended,
                            style: context.type.caption.copyWith(
                                color: p.primaryInk,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                      ],
                      Text(
                          money(parseNum(o['grand_total']) ?? 0,
                              currency: '${o['currency'] ?? 'TRY'}'),
                          style: context.type.body
                              .copyWith(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 6),
      ],
    ]);
  }

  Widget _option({
    required IconData icon,
    required String title,
    required String sub,
    String? badge,
    required VoidCallback? onTap,
  }) {
    final p = context.palette;
    // onTap null: secenek bu durumda kullanilamaz (aciklama sub'da).
    return Opacity(
      opacity: onTap == null ? .55 : 1,
      child: Material(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: badge != null ? p.primary : p.line2,
                  width: badge != null ? 1.4 : 1),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: p.primaryTint,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 20, color: p.primaryInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(title, style: context.type.title),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                color: p.primary,
                                borderRadius: BorderRadius.circular(999)),
                            child: Text(badge,
                                style: context.type.micro.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: p.onPrimary)),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 4),
                      Text(sub,
                          style: context.type.label.copyWith(
                              fontWeight: FontWeight.w400, height: 1.35)),
                    ]),
              ),
            ]),
          ),
        ),
      ),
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
      focusedBorder: b(p.primary),
    );
  }

  Widget _back() => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _busy
              ? null
              : () => setState(() {
                    _step = _Step.choose;
                    _error = null;
                  }),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: Text(context.l10n.signingBack),
        ),
      );

  Widget _link() {
    final p = context.palette;
    if (_loadingLink) {
      return const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()));
    }
    final l = context.l10n;
    final sig = signatureBytes(_signature);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _back(),
      _title(l.signingApprovalLinkTitle, l.signingApprovalLinkSubtitle),
      Text(l.signingApprovalYourSignature,
          style: context.type.caption
              .copyWith(fontWeight: FontWeight.w800, letterSpacing: .6)),
      const SizedBox(height: 6),
      Container(
        height: 84,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          // Imza murekkebi koyu; zemin her temada beyaz kalmali (onPrimary
          // iki temada da beyaz).
          color: p.onPrimary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: sig == null ? p.danger : p.line2),
        ),
        child: sig == null
            ? Center(
                child: TextButton.icon(
                  onPressed: _drawSignature,
                  icon: const Icon(Icons.draw_outlined, size: 18),
                  label: Text(l.signingApprovalAddSignature),
                ),
              )
            : Row(children: [
                Expanded(child: Image.memory(sig, fit: BoxFit.contain)),
                TextButton(
                    onPressed: _drawSignature, child: Text(l.signingChange)),
              ]),
      ),
      const SizedBox(height: 16),
      TextField(
          controller: _name,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          decoration: _dec(l.signingApprovalRecipientName)),
      const SizedBox(height: 10),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        onChanged: (_) {
          if (_emailError != null) setState(() => _emailError = null);
        },
        decoration: _dec(l.signingApprovalRecipientEmail)
            .copyWith(errorText: _emailError),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: p.surfaceAlt, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.mail_outline, size: 16, color: p.ink2),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l.signingApprovalMailInfo,
              style: context.type.caption.copyWith(color: p.ink2, height: 1.4),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      _errorBox(),
      FilledButton.icon(
        onPressed: _busy ? null : _sendLink,
        icon: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.send_outlined, size: 18),
        label: Text(l.signingApprovalSend,
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    ]);
  }

  Widget _pdf() {
    final p = context.palette;
    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _back(),
      _title(l.signingApprovalPdfOption, l.signingApprovalPdfSubtitle),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: p.surfaceAlt, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 16, color: p.ink2),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l.signingApprovalPdfCancelsLink,
                style: context.type.caption.copyWith(color: p.ink2)),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      _errorBox(),
      FilledButton.icon(
        onPressed: _busy ? null : _makePdf,
        icon: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.picture_as_pdf_outlined, size: 18),
        label: Text(
            _pdfReq == null
                ? l.signingApprovalMakePdf
                : l.signingApprovalRemakePdf,
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    ]);
  }
}
