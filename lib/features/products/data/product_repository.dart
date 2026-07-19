import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class ProductRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<List<Map<String, dynamic>>> list({
    String? q,
    String? category,
    String? brand,
    double? priceMin,
    double? priceMax,
  }) async {
    final resp = await _dio.get('/products', queryParameters: {
      'limit': 200,
      if (q != null && q.isNotEmpty) 'q': q,
      if (category != null && category.isNotEmpty) 'category': category,
      if (brand != null && brand.isNotEmpty) 'brand': brand,
      if (priceMin != null) 'price_min': priceMin,
      if (priceMax != null) 'price_max': priceMax,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Filtre secenekleri: {categories:[], brands:[], price_min, price_max}.
  Future<Map<String, dynamic>> facets() async {
    final resp = await _dio.get('/products/facets');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/products/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> create(Map<String, dynamic> body) async => _dio.post('/products', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/products/$id', data: body);
  Future<void> delete(String id) async => _dio.delete('/products/$id');

  /// Gorsel sec+yukle, sonra urune image_url olarak yaz.
  Future<void> setImage(String id, XFile file) async {
    final url = await _upload(file);
    await update(id, {'image_url': url});
  }

  Future<String> _upload(XFile file) async {
    final MultipartFile mf = kIsWeb
        ? MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name)
        : await MultipartFile.fromFile(file.path, filename: file.name);
    final form = FormData.fromMap({'file': mf, 'folder': 'products'});
    final resp = await _dio.post('/uploads', data: form);
    return resp.data['data']['url'] as String;
  }
}
