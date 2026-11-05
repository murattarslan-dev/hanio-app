import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/file_links.dart';
import '../../../../core/widgets/private_image.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';

/// Cek/senet dosyasi icin ust sinir (API ile ayni).
const kMaxCheckFileBytes = 10 * 1024 * 1024;

/// Dosya adindan MIME: foto ya da PDF; digerleri null (kabul edilmez).
String? checkFileMime(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'heic' || 'heif' => 'image/heic',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    _ => null,
  };
}

bool isPdfFile(Map<String, dynamic> f) =>
    (f['mime_type'] ?? '').toString() == 'application/pdf' ||
    (f['file_name'] ?? f['url'] ?? '')
        .toString()
        .toLowerCase()
        .endsWith('.pdf');

/// Cek/senet belgeleri: foto (kamera/galeri) ya da PDF ekleme, onizleme, silme.
/// Dosya secilince [upload] ile yuklenir ve [onAdded] ile ust widget'a verilir;
/// liste ([files]) ust widget'ta tutulur.
class CheckAttachmentsField extends StatefulWidget {
  const CheckAttachmentsField({
    super.key,
    required this.files,
    required this.upload,
    required this.onAdded,
    required this.onRemove,
    this.readOnly = false,
  });

  final List<Map<String, dynamic>> files;
  final Future<Map<String, dynamic>> Function(
      Uint8List bytes, String name, String mime) upload;
  final Future<void> Function(Map<String, dynamic> file) onAdded;
  final Future<void> Function(Map<String, dynamic> file) onRemove;
  final bool readOnly;

  @override
  State<CheckAttachmentsField> createState() => _CheckAttachmentsFieldState();
}

class _CheckAttachmentsFieldState extends State<CheckAttachmentsField> {
  int _uploading = 0;

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pick() async {
    final p = context.palette;
    final src = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Fotoğraf çek'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Galeriden seç'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('PDF seç'),
            onTap: () => Navigator.pop(ctx, 'pdf'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (src == null) return;

    final picked = <(Uint8List, String)>[];
    try {
      if (src == 'pdf') {
        final r = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['pdf'],
          allowMultiple: true,
          withData: true,
        );
        for (final f in r?.files ?? const <PlatformFile>[]) {
          if (f.bytes != null) picked.add((f.bytes!, f.name));
        }
      } else if (src == 'camera') {
        final x = await ImagePicker()
            .pickImage(source: ImageSource.camera, imageQuality: 82);
        if (x != null) picked.add((await x.readAsBytes(), x.name));
      } else {
        final xs = await ImagePicker().pickMultiImage(imageQuality: 82);
        for (final x in xs) {
          picked.add((await x.readAsBytes(), x.name));
        }
      }
    } catch (e) {
      _snack('Dosya seçilemedi');
      return;
    }
    for (final (bytes, name) in picked) {
      await _uploadOne(bytes, name);
    }
  }

  Future<void> _uploadOne(Uint8List bytes, String name) async {
    final mime = checkFileMime(name);
    if (mime == null) {
      return _snack('$name: yalnız fotoğraf ya da PDF eklenebilir');
    }
    if (bytes.length > kMaxCheckFileBytes) {
      return _snack('$name: dosya en fazla 10 MB olabilir');
    }
    setState(() => _uploading++);
    try {
      final f = await widget.upload(bytes, name, mime);
      await widget.onAdded(f);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _uploading--);
    }
  }

  Future<void> _open(Map<String, dynamic> f) async {
    final url = (f['url'] ?? '').toString();
    if (url.isEmpty) return;
    if (isPdfFile(f)) {
      await openFileUrl(url);
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          InteractiveViewer(
              maxScale: 5, child: PrivateImage(url, fit: BoxFit.contain)),
          Positioned(
            right: 4,
            top: 4,
            child: IconButton.filledTonal(
                tooltip: 'Kapat',
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close)),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tiles = <Widget>[
      for (final f in widget.files) _tile(p, f),
      if (_uploading > 0)
        _box(p,
            child: const Center(
                child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2)))),
      if (!widget.readOnly)
        InkWell(
          onTap: _pick,
          borderRadius: BorderRadius.circular(12),
          child: _box(
            p,
            dashed: true,
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.add_a_photo_outlined, color: p.primaryInk, size: 22),
              const SizedBox(height: 4),
              Text('Ekle',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.primaryInk)),
            ]),
          ),
        ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 10, children: tiles),
      if (!widget.readOnly) ...[
        const SizedBox(height: 6),
        Text('Fotoğraf ya da PDF, dosya başına en fazla 10 MB. İsteğe bağlı.',
            style: TextStyle(fontSize: 11.5, color: p.ink3)),
      ],
    ]);
  }

  Widget _box(AppPalette p, {required Widget child, bool dashed = false}) =>
      Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          color: dashed ? p.primaryTint : p.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: dashed ? p.primary.withValues(alpha: 0.35) : p.line2),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _tile(AppPalette p, Map<String, dynamic> f) {
    final pdf = isPdfFile(f);
    final name = (f['file_name'] ?? '').toString();
    return Stack(clipBehavior: Clip.none, children: [
      InkWell(
        onTap: () => _open(f),
        borderRadius: BorderRadius.circular(12),
        child: _box(
          p,
          child: pdf
              ? Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.picture_as_pdf_outlined,
                            color: p.danger, size: 26),
                        const SizedBox(height: 4),
                        Text(name.isEmpty ? 'PDF' : name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 10.5, color: p.ink2)),
                      ]),
                )
              : PrivateImage(
                  (f['url'] ?? '').toString(),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Icon(Icons.image_outlined, color: p.ink3),
                ),
        ),
      ),
      // Kaldir: 44 dp dokunma alani (kosede kucuk daire gorunur); onay /
      // geri alma ust widget'in [onRemove]'undadir.
      if (!widget.readOnly)
        Positioned(
          right: 0,
          top: 0,
          child: Tooltip(
            message: 'Belgeyi kaldır',
            child: Semantics(
              button: true,
              label: 'Belgeyi kaldır',
              child: InkResponse(
                radius: 22,
                onTap: () => widget.onRemove(f),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          color: p.onSurface, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(3),
                      child: Icon(Icons.close, size: 15, color: p.surface),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
