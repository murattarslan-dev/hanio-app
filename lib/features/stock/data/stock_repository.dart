import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/barcode.dart';

class StockRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<List<Map<String, dynamic>>> movements(
      {String? warehouseId, String? productId}) async {
    final resp = await _dio.get('/stock-movements', queryParameters: {
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouse_id': warehouseId,
      if (productId != null && productId.isNotEmpty) 'product_id': productId,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Sayfali hareket listesi (GET /stock-movements?page=): `meta.total` ve
  /// satirda `product_name`. Eski API sayfa parametresini yok sayip duz dizi
  /// dondurur; o durumda total = gelen kayit sayisi olur.
  Future<({List<Map<String, dynamic>> items, int total})> movementsPage(
      {String? warehouseId, String? type, int page = 1, int limit = 50}) async {
    final resp = await _dio.get('/stock-movements', queryParameters: {
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouse_id': warehouseId,
      if (type != null && type.isNotEmpty) 'type': type,
      'page': page,
      'limit': limit,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    var items = data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    // Eski API type filtresini bilmiyorsa istemcide de suz.
    if (type != null && type.isNotEmpty) {
      items = items.where((m) => m['type'] == type).toList();
    }
    final total =
        (resp.data['meta']?['total'] as num?)?.toInt() ?? items.length;
    return (items: items, total: total);
  }

  /// Urun id -> ad. [need] verilirse istenen tum id'ler bulunana ya da liste
  /// bitene kadar sayfa sayfa okunur (API sayfa basina en fazla 100 dondurur;
  /// en fazla [maxPages] sayfa).
  Future<Map<String, String>> productNames(
      {Set<String>? need, int maxPages = 20}) async {
    final out = <String, String>{};
    for (var page = 1; page <= maxPages; page++) {
      final resp = await _dio
          .get('/products', queryParameters: {'limit': 100, 'page': page});
      final data = (resp.data['data'] as List?) ?? const [];
      for (final e in data) {
        out[(e['id'] ?? '').toString()] = (e['name'] ?? '').toString();
      }
      final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? 0;
      if (data.length < 100 || out.length >= total) break;
      if (need == null || need.every(out.containsKey)) break;
    }
    return out;
  }

  Future<Map<String, String>> warehouseNames({bool activeOnly = false}) async {
    final resp = await _dio.get('/warehouses', queryParameters: {
      'limit': 100,
      if (activeOnly) 'active': 'true',
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }

  Future<Map<String, String>> userNames() async {
    final resp = await _dio.get('/companies/users');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }

  /// Stok hareketi (in/out/transfer/adjustment). [allowExpired]: transferde
  /// SKT'si gecmis parti onayi.
  Future<Map<String, dynamic>> move(Map<String, dynamic> body,
      {bool allowExpired = false}) async {
    final resp = await _dio.post('/stock-movements',
        data: {...body, if (allowExpired) 'allow_expired': true});
    return _map(resp.data['data']);
  }

  /// Depodaki partiler (FEFO sirali), lotsuz bakiye ve stoktaki seriler.
  Future<Map<String, dynamic>> lots(
      {required String warehouseId, required String productId}) async {
    final resp = await _dio.get('/stock/lots', queryParameters: {
      'warehouse_id': warehouseId,
      'product_id': productId
    });
    return _map(resp.data['data']);
  }

  /// SKT'si [days] gun icinde dolacak (gecmisler dahil) stok.
  Future<({List<Map<String, dynamic>> items, int expired})> expiring(
      {int days = 90, String? warehouseId}) async {
    final resp = await _dio.get('/stock/expiring', queryParameters: {
      'days': days,
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouse_id': warehouseId,
    });
    return (
      items: _list(resp.data['data']),
      expired: (resp.data['meta']?['expired_count'] as num?)?.toInt() ?? 0,
    );
  }

  // --- Giris belgeleri (SGF-0001) ---

  Future<({List<Map<String, dynamic>> items, int total})> receipts(
      {String? warehouseId,
      String? status,
      int page = 1,
      int limit = 20}) async {
    final resp = await _dio.get('/stock-receipts', queryParameters: {
      'page': page,
      'limit': limit,
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouse_id': warehouseId,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    final items = _list(resp.data['data']);
    return (
      items: items,
      total: (resp.data['meta']?['total'] as num?)?.toInt() ?? items.length
    );
  }

  /// {receipt, lines}
  Future<Map<String, dynamic>> receipt(String id) async =>
      _map((await _dio.get('/stock-receipts/$id')).data['data']);

  Future<Map<String, dynamic>> createReceipt(Map<String, dynamic> body) async =>
      _map((await _dio.post('/stock-receipts', data: body)).data['data']);

  Future<Map<String, dynamic>> cancelReceipt(String id) async =>
      _map((await _dio.post('/stock-receipts/$id/cancel')).data['data']);

  // --- Sayim (SAY-0001) ---

  Future<({List<Map<String, dynamic>> items, int total})> counts(
      {String? warehouseId, String? status, int page = 1}) async {
    final resp = await _dio.get('/stock-counts', queryParameters: {
      'page': page,
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouse_id': warehouseId,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    final items = _list(resp.data['data']);
    return (
      items: items,
      total: (resp.data['meta']?['total'] as num?)?.toInt() ?? items.length
    );
  }

  /// {count, lines}
  Future<Map<String, dynamic>> count(String id) async =>
      _map((await _dio.get('/stock-counts/$id')).data['data']);

  Future<Map<String, dynamic>> createCount(String warehouseId,
          {String? note}) async =>
      _map((await _dio.post('/stock-counts', data: {
        'warehouse_id': warehouseId,
        if (note != null && note.isNotEmpty) 'note': note,
      }))
          .data['data']);

  Future<Map<String, dynamic>> saveCountLines(
          String id, List<Map<String, dynamic>> lines) async =>
      _map((await _dio.put('/stock-counts/$id/lines', data: {'lines': lines}))
          .data['data']);

  Future<Map<String, dynamic>> completeCount(String id) async =>
      _map((await _dio.post('/stock-counts/$id/complete')).data['data']);

  Future<Map<String, dynamic>> cancelCount(String id) async =>
      _map((await _dio.post('/stock-counts/$id/cancel')).data['data']);

  /// Okutulan koda uyan aktif urunler (GS1 ise GTIN ile; bosluk/tire ve
  /// bastaki sifir farki yok sayilir).
  Future<List<Map<String, dynamic>>> productsByBarcode(String code) async {
    final resp = await _dio.get('/products', queryParameters: {
      'barcode': productBarcodeOf(code),
      'limit': 20,
      'active': true
    });
    return [
      for (final e in _list(resp.data['data']))
        if (sameBarcode(e['barcode'], code)) e,
    ];
  }

  /// Aktif tedarikci arama (ada gore, sunucuda).
  Future<List<Map<String, dynamic>>> searchSuppliers(String q) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 50,
      'active': true,
      'role': 'supplier',
      if (q.trim().isNotEmpty) 'q': q.trim(),
    });
    return _list(resp.data['data']);
  }

  static Map<String, dynamic> _map(Object? v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static List<Map<String, dynamic>> _list(Object? v) => [
        for (final e in (v as List? ?? const []))
          Map<String, dynamic>.from(e as Map)
      ];
}
