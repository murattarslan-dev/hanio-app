import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/barcode.dart';

List<Map<String, dynamic>> _list(dynamic data) => ((data as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

/// Iade/degisim kayitlari (API: /returns) ve formlarin ihtiyac duydugu
/// secim listeleri (musteri, siparis, depo, kasa, urun).
class ReturnRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// [kind]: return | exchange, [direction]: sale | purchase, [status]: active |
  /// cancelled (bos = hepsi).
  Future<({List<Map<String, dynamic>> items, int total})> list(
      {String kind = '',
      String direction = '',
      String status = '',
      String? customerId,
      String? orderId,
      String q = '',
      int page = 1,
      int limit = 20}) async {
    final resp = await _dio.get('/returns', queryParameters: {
      if (q.trim().isNotEmpty) 'q': q.trim(),
      'page': page,
      'limit': limit,
      if (kind.isNotEmpty) 'kind': kind,
      if (direction.isNotEmpty) 'direction': direction,
      if (status.isNotEmpty) 'status': status,
      if (customerId != null) 'customer_id': customerId,
      if (orderId != null) 'order_id': orderId,
    });
    final data = _list(resp.data['data']);
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data, total: total);
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/returns/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/returns', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Iade/degisimi iptal eder (API tum etkileri ters kayitla geri alir).
  Future<Map<String, dynamic>> cancel(String id, {String? reason}) async {
    final resp = await _dio.post('/returns/$id/cancel',
        data: {if (reason != null && reason.isNotEmpty) 'reason': reason});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// {order: {id, code, currency, warehouse_id, open_amount, ...}, items: [...]}
  Future<Map<String, dynamic>> returnable(String orderId) async {
    final resp = await _dio
        .get('/returns/returnable', queryParameters: {'order_id': orderId});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Partnerin iade edilebilir kalemi olan siparisleri ([direction]: sale |
  /// purchase); [productId] verilirse yalniz o urunu (ya da kategorisini) icerenler.
  Future<List<Map<String, dynamic>>> returnableOrders(String customerId,
      {String? productId, String direction = 'sale'}) async {
    final resp = await _dio.get('/orders', queryParameters: {
      'customer_id': customerId,
      'returnable': true,
      'direction': direction,
      if (productId != null) 'product_id': productId,
      'limit': 100,
    });
    return _list(resp.data['data']);
  }

  /// Urunu iceren, teslimati acik siparisler (barkoddan teslimat).
  Future<List<Map<String, dynamic>>> openDeliveryOrders(
      String productId) async {
    final resp = await _dio.get('/orders', queryParameters: {
      'product_id': productId,
      'open_delivery': true,
      'limit': 50
    });
    return _list(resp.data['data']);
  }

  /// Aktif partner arama (ada gore, sunucuda). [role]: customer | supplier.
  Future<List<Map<String, dynamic>>> searchPartners(
      {String q = '', String role = 'customer'}) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 50,
      'active': true,
      'role': role,
      if (q.trim().isNotEmpty) 'q': q.trim(),
    });
    return _list(resp.data['data']);
  }

  /// Tek partner (on secili partnerin adi icin).
  Future<Map<String, dynamic>> partner(String id) async {
    final resp = await _dio.get('/customers/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, String>> partnerNames() async {
    final resp = await _dio.get('/customers', queryParameters: {'limit': 100});
    return {
      for (final e in _list(resp.data['data']))
        '${e['id']}': '${e['name'] ?? ''}'
    };
  }

  /// [activeOnly]: formlarda pasif depo secilemez (detayda ad icin hepsi).
  Future<Map<String, String>> warehouseNames({bool activeOnly = false}) async {
    final resp = await _dio.get('/warehouses', queryParameters: {
      'limit': 100,
      if (activeOnly) 'active': 'true',
    });
    return {
      for (final e in _list(resp.data['data']))
        '${e['id']}': '${e['name'] ?? ''}'
    };
  }

  /// Nakit iade/tahsilat icin kasalar (cek portfoyu ve tedarikciye bagli hesap
  /// haric, aktif). Bagli hesap yalniz musteri tahsilatinda kullanilir (API reddeder).
  Future<List<Map<String, dynamic>>> cashAccounts() async {
    final resp = await _dio.get('/cash-accounts');
    return [
      for (final a in _list(resp.data['data']))
        if (a['type'] != 'check_portfolio' &&
            a['is_active'] != false &&
            (a['supplier_id'] ?? '').toString().isEmpty)
          a,
    ];
  }

  Future<Map<String, dynamic>> product(String id) async {
    final resp = await _dio.get('/products/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Okutulan koda uyan aktif (active: false ise pasif) urun; bicim farklari yok sayilir.
  Future<Map<String, dynamic>?> productByBarcode(String code,
      {bool active = true}) async {
    final resp = await _dio.get('/products', queryParameters: {
      'barcode': productBarcodeOf(code),
      'limit': 20,
      'active': active
    });
    for (final e in _list(resp.data['data'])) {
      if (sameBarcode(e['barcode'], code)) return e;
    }
    return null;
  }

  /// Urunun depolardaki stoklari.
  Future<List<Map<String, dynamic>>> productStocks(String id) async {
    final resp = await _dio.get('/products/$id/stocks');
    return _list(resp.data['data']);
  }

  /// Guncel kurlar: {'USD': 34.2, 'EUR': 37.1} (TRY karsiligi).
  Future<Map<String, double>> latestRates() async {
    final resp = await _dio.get('/exchange-rates/latest');
    return {
      for (final e in _list(resp.data['data']))
        '${e['currency'] ?? ''}': (e['rate'] as num?)?.toDouble() ?? 0,
    };
  }
}
