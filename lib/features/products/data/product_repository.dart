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
    final r = await listPaged(
        q: q,
        category: category,
        brand: brand,
        priceMin: priceMin,
        priceMax: priceMax,
        limit: 200);
    return r.items;
  }

  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    String? category,
    String? brand,
    double? priceMin,
    double? priceMax,
    bool lowStock = false,
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/products', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (category != null && category.isNotEmpty) 'category': category,
      if (brand != null && brand.isNotEmpty) 'brand': brand,
      if (priceMin != null) 'price_min': priceMin,
      if (priceMax != null) 'price_max': priceMax,
      if (lowStock) 'low_stock': 1,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<String> uploadImage(XFile file) async => _upload(file);

  /// Filtre secenekleri: {categories:[], brands:[], price_min, price_max}.
  Future<Map<String, dynamic>> facets() async {
    final resp = await _dio.get('/products/facets');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Guncel kurlar (1 doviz = ? TRY): kademe fiyatinda maliyet ipucu icin.
  Future<Map<String, double>> latestRates() async {
    final resp = await _dio.get('/exchange-rates/latest');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['currency'] ?? '').toString(): (e['rate'] as num?)?.toDouble() ?? 0,
    };
  }

  /// Urunun depo bazinda stoklari (warehouse_name, quantity, reserved_quantity,
  /// available_quantity). Depo adina gore sirali.
  Future<List<Map<String, dynamic>>> stocks(String id) async {
    final resp = await _dio.get('/products/$id/stocks');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/products/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Yeni urun; olusan kaydi (id dahil) doner.
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/products', data: body);
    final data = resp.data is Map ? resp.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/products/$id', data: body);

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
