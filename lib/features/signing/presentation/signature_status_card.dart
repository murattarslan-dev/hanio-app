import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/l10n.dart';
import '../data/sign_document.dart';
import '../data/signed_documents.dart';
import '../data/signing_repository.dart';
import '../logic/signing_status.dart';
import 'approval_sheet.dart';
import 'signed_document_page.dart';

const _maxUploadBytes = 15 * 1024 * 1024;

/// Siparis detayinda imza sureci: gonderildi/acildi/imzalandi/reddedildi,
/// islak imzali belge yukleme, linki iptal. Imzali talepte belgeler
/// (imzali teklif + sozlesme ya da yuklenen imzali belge ve gonderilen
/// teklif) siparisin her durumunda gorulur, gonderilir ve indirilir
/// ([signatureCardVisible], [signedDocuments]).
class SignatureStatusCard extends StatefulWidget {
  const SignatureStatusCard(
      {super.key,
      required this.order,
      required this.onChanged,
      this.onResend,
      this.onShare});

  final Map<String, dynamic> order;

  /// Teklif durumu degisti (onaylandi) -> detay yeniden yuklensin.
  final VoidCallback onChanged;

  /// "Yeniden gonder" -> onay paneli (detay sayfasi acar).
  final VoidCallback? onResend;

  /// Belgeyi e-posta / WhatsApp ile gonder (siparis modulu alici secimini
  /// acar). Verilmezse "Gonder" dugmesi cikmaz.
  final void Function(SignedPdf doc)? onShare;

  @override
  State<SignatureStatusCard> createState() => _SignatureStatusCardState();
}

class _SignatureStatusCardState extends State<SignatureStatusCard> {
  final _repo = SigningRepository();
  Map<String, dynamic>? _req;
  List<SignedPdf> _docs = const [];
  bool _loading = true;
  bool _busy = false;
  String? _loadError;

  String get _orderId => '${widget.order['id']}';

  @override
  void initState() {
    super.initState();
    signingRevision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    signingRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadError != null && mounted) {
      setState(() {
        _loadError = null;
        _loading = true;
      });
    }
    try {
      final rows = await _repo.requests(_orderId);
      final req = currentSignatureRequest(rows);
      if (mounted) {
        setState(() {
          _req = req;
          _docs = req == null ? const [] : signedPdfs(req);
        });
      }
    } catch (e) {
      // Kart gizlenmez: imza durumu (ve islak imza yukleme) gorunmezse
      // kullanici teklifin beklemede oldugunu anlamaz. Hata + tekrar dene.
      if (mounted) setState(() => _loadError = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final l = context.l10n;
    final ok = await confirmAction(context,
        title: l.signingCardCancelTitle,
        message: l.signingCardCancelMessage,
        confirmLabel: l.signingCardCancelLink);
    if (!ok || !mounted) return;
    await _run(() async {
      await _repo.cancel(_orderId, '${_req!['id']}');
      _snack(l.signingCardLinkCancelled);
      await _load();
    });
  }

  Future<void> _sharePdf() => _run(() async {
        final doc = SignDocument(_req!);
        await Printing.sharePdf(bytes: await doc.pdf(), filename: doc.fileName);
      });

  void _view(SignedPdf doc) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        builder: (_) => SignedDocumentPage(doc: doc, onShare: widget.onShare),
      ));

  /// Web'de indirir; mobilde sistemin paylasim/kaydetme penceresi.
  Future<void> _download(SignedPdf doc) => _run(() async {
        await Printing.sharePdf(
            bytes: await doc.bytes(), filename: doc.fileName);
      });

  Future<void> _upload() async {
    final l = context.l10n;
    final src = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: Text(l.signingCardPickPdf),
                onTap: () => Navigator.pop(ctx, 'pdf'),
              )),
          Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(l.signingCardTakePhoto),
                onTap: () => Navigator.pop(ctx, 'camera'),
              )),
          Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l.signingCardPickGallery),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              )),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (src == null) return;
    Uint8List? bytes;
    String name = '';
    try {
      if (src == 'pdf') {
        final f = await FilePicker.pickFile(
            type: FileType.custom, allowedExtensions: const ['pdf']);
        if (f != null) {
          bytes = await f.readAsBytes();
          name = f.name;
        }
      } else {
        final x = await ImagePicker().pickImage(
            source: src == 'camera' ? ImageSource.camera : ImageSource.gallery,
            imageQuality: 85);
        if (x != null) {
          bytes = await x.readAsBytes();
          name = x.name;
        }
      }
    } catch (_) {
      return _snack(l.signingCardFilePickFailed);
    }
    if (bytes == null) return;
    if (bytes.length > _maxUploadBytes) {
      return _snack(l.signingCardFileTooLarge);
    }
    if (!mounted) return;
    // Yukleme teklifi kesin olarak onaylar (cari/odeme plani baslar).
    final ok = await confirmAction(context,
        title: l.signingCardConfirmTitle,
        message: l.signingCardConfirmMessage(
            name.isEmpty ? l.signingCardSelectedFile : name),
        confirmLabel: l.signingCardUploadConfirm,
        destructive: false);
    if (!ok) return;
    final lower = name.toLowerCase();
    final mime = lower.endsWith('.pdf')
        ? 'application/pdf'
        : lower.endsWith('.png')
            ? 'image/png'
            : 'image/jpeg';
    final data = bytes;
    await _run(() async {
      await _repo.uploadSigned(_orderId, '${_req!['id']}', data,
          name.isEmpty ? 'imzali-belge.jpg' : name, mime);
      _snack(l.signingCardUploaded);
      await _load();
      widget.onChanged();
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _req;
    final p = context.palette;
    final l = context.l10n;
    if (_loadError != null) return _errorCard(p);
    if (_loading || r == null || !signatureCardVisible(widget.order, r)) {
      return const SizedBox.shrink();
    }
    final status = r['status'];
    final link = r['method'] == 'link';
    final draft = widget.order['status'] == 'draft';

    final (Color bg, Color fg, IconData icon) = switch (status) {
      'signed' => (p.primaryTint, p.primaryInk, Icons.verified_outlined),
      'declined' => (p.dangerBg, p.danger, Icons.block),
      'pending' || 'viewed' => (p.accentBg, p.accentInk, Icons.hourglass_top),
      _ => (p.surfaceAlt, p.ink2, Icons.link_off),
    };

    final lines = <String>[
      if (link && (r['recipient_email'] ?? '').toString().isNotEmpty)
        '${(r['recipient_name'] ?? '').toString().isEmpty ? '' : '${r['recipient_name']} · '}${r['recipient_email']}',
      if (link && r['sent_at'] != null)
        l.signingCardSent(trDateTime(r['sent_at'])),
      if (r['viewed_at'] != null && status != 'signed')
        l.signingCardViewed(trDateTime(r['viewed_at'])),
      if (status == 'signed')
        link
            ? l.signingCardSignedBy(
                '${r['signer_name'] ?? ''}', trDateTime(r['signed_at']))
            : l.signingCardUploadedAt(
                trDateTime(r['signed_at']),
                (r['file_name'] ?? '').toString().isEmpty
                    ? ''
                    : ' · ${r['file_name']}'),
      if (status == 'declined' &&
          (r['decline_reason'] ?? '').toString().trim().isNotEmpty)
        l.signingCardReason('${r['decline_reason']}'),
      if (status == 'pending' && !link) l.signingCardWetHint,
    ];

    final actions = <Widget>[
      if (signatureOpen(r) && !link) ...[
        FilledButton.icon(
          onPressed: _busy ? null : _upload,
          icon: const Icon(Icons.upload_file, size: 18),
          label: Text(l.signingCardUploadSigned),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _sharePdf,
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: Text(l.signingCardPdf),
        ),
      ],
      if (signatureOpen(r) && link)
        OutlinedButton.icon(
          onPressed: _busy ? null : _cancel,
          icon: const Icon(Icons.link_off, size: 18),
          label: Text(l.signingCardCancelLink),
        ),
      if (draft && !signatureOpen(r) && widget.onResend != null)
        OutlinedButton.icon(
          onPressed: widget.onResend,
          icon: const Icon(Icons.refresh, size: 18),
          label: Text(l.signingCardResend),
        ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(link ? l.signingCardRemote : l.signingCardWet,
                  style: context.type.micro.copyWith(
                      fontWeight: FontWeight.w800, letterSpacing: .6)),
              Text(signatureStatusLabel(r), style: context.type.title),
            ]),
          ),
          if (_busy)
            const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
        ]),
        if (lines.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(line,
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w400, height: 1.35)),
            ),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
        for (final doc in _docs) ...[
          const SizedBox(height: 10),
          _docRow(p, doc),
        ],
      ]),
    );
  }

  /// Imzali belge satiri: ad, alt bilgi ve Goruntule / Gonder / Indir.
  Widget _docRow(AppPalette p, SignedPdf doc) {
    final l = context.l10n;
    final signed = doc.kind != SignedDocKind.sentOffer;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(signed ? Icons.verified_outlined : Icons.picture_as_pdf_outlined,
              size: 20, color: signed ? p.primaryInk : p.ink2),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(doc.title,
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w800)),
              if (doc.subtitle.isNotEmpty)
                Text(doc.subtitle,
                    style: context.type.caption.copyWith(color: p.ink3)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _view(doc),
            icon: const Icon(Icons.visibility_outlined, size: 18),
            label: Text(l.signingDocsView),
          ),
          if (widget.onShare != null)
            Tooltip(
              message: l.signingDocsSendTooltip,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => widget.onShare!(doc),
                icon: const Icon(Icons.send_outlined, size: 18),
                label: Text(l.signingDocsSend),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _download(doc),
            icon: const Icon(
                kIsWeb ? Icons.download_outlined : Icons.share_outlined,
                size: 18),
            label:
                Text(kIsWeb ? l.signingDocsDownload : l.signingDocsShareOther),
          ),
        ]),
      ]),
    );
  }

  Widget _errorCard(AppPalette p) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line),
        ),
        child: Row(children: [
          Icon(Icons.error_outline, color: p.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.l10n.signingCardLoadError('$_loadError'),
                style:
                    context.type.label.copyWith(fontWeight: FontWeight.w400)),
          ),
          TextButton(onPressed: _load, child: Text(context.l10n.commonRetry)),
        ]),
      );
}
