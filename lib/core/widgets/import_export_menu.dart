import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';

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
    _snack(context, 'İndiriliyor…');
    try {
      final resp = await _dio.get(path,
          options: Options(responseType: ResponseType.bytes));
      final bytes = Uint8List.fromList(List<int>.from(resp.data as List));
      await FileSaver.instance.saveFile(
          name: name,
          bytes: bytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.other);
      if (context.mounted) _snack(context, 'İndirildi: $name.xlsx');
    } catch (e) {
      if (context.mounted) _snack(context, apiErrorMessage(e));
    }
  }

  Future<void> _import(BuildContext context) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      if (context.mounted) _snack(context, 'Dosya okunamadı');
      return;
    }
    if (context.mounted) _snack(context, 'Yükleniyor…');
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: file.name),
      });
      final resp = await _dio.post('$basePath/import', data: form);
      final n = resp.data['data']?['imported'] ?? 0;
      if (context.mounted) {
        _snack(context, '$n kayıt içe aktarıldı');
        onImported();
      }
    } catch (e) {
      if (context.mounted) _snack(context, apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'İçe / Dışa aktar',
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
      itemBuilder: (_) => const [
        PopupMenuItem(
            value: 'template',
            child: ListTile(
                leading: Icon(Icons.description_outlined),
                title: Text('Şablon indir'),
                dense: true,
                contentPadding: EdgeInsets.zero)),
        PopupMenuItem(
            value: 'export',
            child: ListTile(
                leading: Icon(Icons.download_outlined),
                title: Text('Dışa aktar (Excel)'),
                dense: true,
                contentPadding: EdgeInsets.zero)),
        PopupMenuItem(
            value: 'import',
            child: ListTile(
                leading: Icon(Icons.upload_file_outlined),
                title: Text('İçe aktar (Excel)'),
                dense: true,
                contentPadding: EdgeInsets.zero)),
      ],
    );
  }
}
