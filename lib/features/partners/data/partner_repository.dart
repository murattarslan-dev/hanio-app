import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../crud/model/field_def.dart';
import '../../crud/model/module_config.dart';

class PartnerRepository {
  final Dio _dio = sl<DioClient>().dio;

  // ---- partner (customers) ----
  Future<List<Map<String, dynamic>>> list({String? q}) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 100,
      if (q != null && q.isNotEmpty) 'q': q,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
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
  color: const Color(0xFF0F6E56),
  itemTitle: (m) => (m['name'] ?? '').toString(),
  fields: const [
    FieldDef('name', 'Ad Soyad', required: true),
    FieldDef('title', 'Unvan'),
    FieldDef('phone', 'Telefon', type: FieldType.phone),
    FieldDef('email', 'E-posta', type: FieldType.email),
    FieldDef('is_primary', 'Birincil baglanti', type: FieldType.toggle),
  ],
);
