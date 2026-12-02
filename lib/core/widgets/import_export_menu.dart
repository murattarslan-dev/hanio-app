import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../di/locator.dart';
import '../network/api_error.dart';
import '../network/dio_client.dart';

/// Partner/urun listeleri icin Excel ice/disa aktarma menusu.
/// basePath: '/customers' | '/products'. onImported: basarili import sonrasi liste yenile.
class ImportExportMenu extends StatelessWidget {
  const ImportExportMenu({
    super.key,
    required this.basePath,
    required this.fileBase,
    required this.onImported,
  });

  final String basePath; // /customers
  final String fileBase; // partnerler / urunler
  final VoidCallback onImported;

  Dio get _dio => sl<DioClient>().dio;

  void _snack(BuildContext c, String m) =>
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _download(BuildContext context, String path, String name) async {
    final l = context.l10n;
    _snack(context, l.coreImportDownloading);
    try {
      final resp = await _dio.get(path,
          options: Options(responseType: ResponseType.bytes));
      final bytes = Uint8List.fromList(List<int>.from(resp.data as List));
      await FileSaver.instance.saveFile(
          name: name,
          bytes: bytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.other);
      if (context.mounted) {
        _snack(context, l.coreImportDownloaded('$name.xlsx'));
      }
    } catch (e) {
      if (context.mounted) _snack(context, apiErrorMessage(e));
    }
  }

  Future<void> _import(BuildContext context) async {
    final l = context.l10n;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (file == null) return;
    // file_picker 13: icerik secimden sonra okunur (withData kaldirildi).
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (e) {
      if (context.mounted) _snack(context, l.coreImportReadFailed);
      return;
    }
    if (context.mounted) _snack(context, l.coreImportUploading);
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: file.name),
      });
      final resp = await _dio.post('$basePath/import', data: form);
      final n = resp.data['data']?['imported'] ?? 0;
      if (context.mounted) {
        _snack(context, l.coreImportDone(n is num ? n.toInt() : 0));
        onImported();
      }
    } catch (e) {
      if (context.mounted) _snack(context, apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopupMenuButton<String>(
      tooltip: l.coreImportMenuTooltip,
      icon: const Icon(Icons.import_export),
      onSelected: (v) {
        switch (v) {
          case 'template':
            _download(
                context, '$basePath/import-template', '${fileBase}_sablon');
          case 'export':
            _download(context, '$basePath/export', fileBase);
          case 'import':
            _import(context);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
            value: 'template',
            child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(l.coreImportTemplate),
                dense: true,
                contentPadding: EdgeInsets.zero)),
        PopupMenuItem(
            value: 'export',
            child: ListTile(
                leading: const Icon(Icons.download_outlined),
                title: Text(l.coreImportExport),
                dense: true,
                contentPadding: EdgeInsets.zero)),
        PopupMenuItem(
            value: 'import',
            child: ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: Text(l.coreImportImport),
                dense: true,
                contentPadding: EdgeInsets.zero)),
      ],
    );
  }
}
