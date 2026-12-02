import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/barcode.dart';

class OrderRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list({
    String? status,
    String? paymentStatus,
    String? deliveryStatus,
    String? customerId,
    String? direction,
    String? dateFrom,
    String? dateTo,
    double? minTotal,
    double? maxTotal,
    int page = 1,
    int limit = 20,
    String? query,
  }) async {
    final resp = await _dio.get('/orders', queryParameters: {
      'page': page,
      'limit': limit,
      // Serbest arama: musteri adi ya da siparis kodu (sunucuda).
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (status != null && status.isNotEmpty) 'status': status,
      if (paymentStatus != null && paymentStatus.isNotEmpty)
        'payment_status': paymentStatus,
      if (deliveryStatus != null && deliveryStatus.isNotEmpty)
        'delivery_status': deliveryStatus,
      if (customerId != null && customerId.isNotEmpty)
        'customer_id': customerId,
      if (direction != null && direction.isNotEmpty) 'direction': direction,
      if (dateFrom != null && dateFrom.isNotEmpty) 'date_from': dateFrom,
      if (dateTo != null && dateTo.isNotEmpty) 'date_to': dateTo,
      if (minTotal != null) 'min_total': minTotal,
      if (maxTotal != null) 'max_total': maxTotal,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/orders/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/orders', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Kaydedilmis TASLAK teklifi tamamen yeniden yazar (PUT; durum degismez).
  Future<Map<String, dynamic>> update(
      String id, Map<String, dynamic> body) async {
    final resp = await _dio.put('/orders/$id', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> setStatus(String id, String status) async =>
      _dio.patch('/orders/$id/status', data: {'status': status});

  /// Musterinin acik (taslak) satis teklifleri; "Diger acik teklifleri iptal et"
  /// onerisi icin (en fazla 50, API toplu iptal sinirlariyla ayni).
  Future<List<Map<String, dynamic>>> openQuotes(String customerId) async =>
      (await list(
              customerId: customerId,
              status: 'draft',
              direction: 'sale',
              limit: 50))
          .items;

  /// Taslak satis tekliflerini toplu iptal eder (hepsi ya da hicbiri; hak iadesi
  /// ve acik imza taleplerinin kapanmasi API'de).
  Future<void> cancelQuotes(List<String> ids) async =>
      _dio.post('/orders/cancel-batch', data: {'ids': ids});

  /// Iptal edilmis, hic onaylanmamis teklifleri siler (hepsi ya da hicbiri).
  Future<void> deleteQuotes(List<String> ids) async => ids.length == 1
      ? _dio.delete('/orders/${Uri.encodeComponent(ids.first)}')
      : _dio.post('/orders/delete-batch', data: {'ids': ids});

  /// Teslimat: kalemleri (order_item_id + warehouse_id + quantity) teslim eder,
  /// urunlu kalemlerde depodan stok cikisi yapar.
  /// [deliveredAt]: teslimatin gercekte oldugu tarih (gecmise donuk olabilir).
  /// Bos birakilirsa sunucu "simdi" kabul eder.
  /// [allowExpired]: SKT'si gecmis partiden verilmesine kullanici onayi
  /// (yoksa API 400 expired_lot doner).
  Future<void> deliver(String id, List<Map<String, dynamic>> lines,
          {DateTime? deliveredAt,
          String? contactId,
          bool allowExpired = false}) async =>
      _dio.post('/orders/$id/deliver', data: {
        if (contactId != null) 'contact_id': contactId,
        'lines': lines,
        if (deliveredAt != null) 'delivered_at': deliveredAt.toIso8601String(),
        if (allowExpired) 'allow_expired': true,
      });

  /// Depodaki partiler (FEFO), stoktaki seriler ve lotsuz bakiye.
  Future<Map<String, dynamic>> stockLots(
      String warehouseId, String productId) async {
    final resp = await _dio.get('/stock/lots', queryParameters: {
      'warehouse_id': warehouseId,
      'product_id': productId
    });
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Teslimat depo secimi icin: id -> ad.
  /// Pasif depolar listelenmez (pasif depoya stok hareketi yapilamaz).
  Future<Map<String, String>> warehouseNames() async {
    final resp = await _dio
        .get('/warehouses', queryParameters: {'limit': 100, 'active': 'true'});
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }

  /// Aramali musteri secimi: ada gore sunucuda arar (bos sorgu = son
  /// eklenenler). Filtrede pasif partnerler de gelir (eski siparisleri
  /// bulunabilsin). Teklif formunda [role] (customer | supplier) yone gore
  /// suzer, [activeOnly] pasifleri gizler (pasif partnere teklif acilmaz).
  Future<List<Map<String, dynamic>>> searchPartners(String q,
      {String? role, bool activeOnly = false}) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 50,
      if (activeOnly) 'active': true,
      if (role != null) 'role': role,
      if (q.trim().isNotEmpty) 'q': q.trim(),
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Yetkili kisi (baglanti) secimi: secili partnerin kisileri.
  Future<List<Map<String, dynamic>>> contacts(String customerId) async {
    final resp = await _dio
        .get('/contacts', queryParameters: {'customer_id': customerId});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Urun kalemleri icin: fiyat/kdv otomatik doldurma.
  /// Yalniz aktif urunler (pasif urun teklifte secilemez).
  Future<List<Map<String, dynamic>>> products() async {
    final resp = await _dio
        .get('/products', queryParameters: {'limit': 200, 'active': true});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Tek urun (teslimatta takip turu icin; 200'luk liste sinirina takilmaz).
  Future<Map<String, dynamic>> product(String id) async {
    final resp = await _dio.get('/products/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Kategorideki aktif urunler: kategori kaleminin teslimatinda secilir.
  Future<List<Map<String, dynamic>>> categoryProducts(String category) async {
    final resp = await _dio.get('/products',
        queryParameters: {'category': category, 'limit': 200});
    final data = (resp.data['data'] as List?) ?? const [];
    return [
      for (final e in data)
        if ((e as Map)['is_active'] != false) Map<String, dynamic>.from(e),
    ];
  }

  /// Barkoda uyan urun (sunucuda `barcode=` ile arar; 200'luk liste sinirina
  /// takilmaz). Bosluk/tire ve bastaki sifir farki yok sayilir (sameBarcode).
  Future<Map<String, dynamic>?> productByBarcode(String code) async {
    final resp = await _dio.get('/products', queryParameters: {
      'barcode': productBarcodeOf(code),
      'limit': 20,
      'active': true
    });
    final data = (resp.data['data'] as List?) ?? const [];
    for (final e in data) {
      if (sameBarcode((e as Map)['barcode'], code)) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  /// PDF ozeti icin: kullanicinin firma kimligi.
  Future<Map<String, dynamic>> company() async {
    final resp = await _dio.get('/companies');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// PDF ozeti icin: partnerin (musteri/tedarikci) tam kaydi.
  Future<Map<String, dynamic>> customerDetail(String id) async {
    final resp = await _dio.get('/customers/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// PDF ozeti icin: "Duzenleyen" adini cozmek uzere ekip listesi.
  /// Siparis yanitinda yalnizca user_id var; ad bu listeden eslestirilir.
  Future<List<Map<String, dynamic>>> teamUsers() async {
    final resp = await _dio.get('/companies/users');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Guncel kurlar: {'USD': 34.2, 'EUR': 37.1}
  Future<Map<String, double>> latestRates() async {
    final resp = await _dio.get('/exchange-rates/latest');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['currency'] ?? '').toString(): (e['rate'] as num?)?.toDouble() ?? 0,
    };
  }
}
