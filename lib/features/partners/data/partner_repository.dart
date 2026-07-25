import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../crud/model/field_def.dart';
import '../../crud/model/module_config.dart';

class PartnerRepository {
  final Dio _dio = sl<DioClient>().dio;

  // ---- partner (customers) ----
  Future<List<Map<String, dynamic>>> list({String? q}) async {
    final r = await listPaged(q: q, limit: 100);
    return r.items;
  }

  /// Sayfali liste: items + toplam kayit (pager icin).
  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    String? role, // customer | supplier | null
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (role != null && role.isNotEmpty) 'role': role,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(), total: total);
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/customers/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> ledger(String id) async {
    final resp = await _dio.get('/customers/$id/ledger');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> create(Map<String, dynamic> body) async => _dio.post('/customers', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/customers/$id', data: body);
  Future<void> delete(String id) async => _dio.delete('/customers/$id');

  Future<String> uploadImage(XFile file) async {
    final MultipartFile mf = kIsWeb
        ? MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name)
        : await MultipartFile.fromFile(file.path, filename: file.name);
    final form = FormData.fromMap({'file': mf, 'folder': 'partners'});
    final resp = await _dio.post('/uploads', data: form);
    return resp.data['data']['url'] as String;
  }

  // ---- contacts ----
  Future<List<Map<String, dynamic>>> contacts(String customerId) async {
    final resp = await _dio.get('/contacts', queryParameters: {'customer_id': customerId});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> createContact(Map<String, dynamic> body) async =>
      _dio.post('/contacts', data: body);
  Future<void> updateContact(String id, Map<String, dynamic> body) async =>
      _dio.patch('/contacts/$id', data: body);
  Future<void> deleteContact(String id) async => _dio.delete('/contacts/$id');
}

/// Baglanti ekle/duzenle formu (openCrudForm ile kullanilir).
final contactFormConfig = ModuleConfig(
  key: 'contacts',
  path: 'contacts',
  title: 'Baglanti',
  icon: Icons.person_outline,
  color: const Color(0xFF0F766E),
  itemTitle: (m) => (m['name'] ?? '').toString(),
  fields: const [
    FieldDef('name', 'Ad Soyad', required: true),
    FieldDef('title', 'Unvan'),
    FieldDef('phone', 'Telefon', type: FieldType.phone),
    FieldDef('email', 'E-posta', type: FieldType.email),
    FieldDef('is_primary', 'Birincil baglanti', type: FieldType.toggle),
  ],
);
