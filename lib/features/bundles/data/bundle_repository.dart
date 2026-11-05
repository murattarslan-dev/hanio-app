import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/barcode.dart';
import 'bundle_pricing.dart';

class BundleRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    bool? active,
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/bundles', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (active != null) 'active': active,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/bundles/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Body: {name, code?, description?, price, currency, is_active,
  ///        items:[{product_id | category, quantity}]}
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/bundles', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// PUT: paketi ve bilesen listesini tamamen degistirir.
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.put('/bundles/$id', data: body);

  /// Paket silinmez; pasife alinir / aktiflesir. Pasif urun iceren paket
  /// aktiflestirilemez (sunucu reddeder).
  Future<void> setActive(String id, bool active) async =>
      _dio.patch('/bundles/$id/active', data: {'is_active': active});

  /// Urun secici: sayfali arama (ad / SKU / barkod). Arama bossa en cok
  /// satilanlar once gelir (sort=popular); [customerId] verilirse once o
  /// partnere satilanlar, [direction]=purchase ise tedarikciden alinanlar.
  Future<({List<Map<String, dynamic>> items, int total})> searchProducts(
    String q, {
    int page = 1,
    int limit = 20,
    String? customerId,
    String direction = 'sale',
  }) async {
    final resp = await _dio.get('/products', queryParameters: {
      'page': page,
      'limit': limit,
      'active': true, // pasif urun teklif/pakete eklenemez
      if (q.isNotEmpty) 'q': q,
      if (q.isEmpty) 'sort': 'popular',
      if (q.isEmpty && customerId != null) 'customer_id': customerId,
      if (q.isEmpty) 'direction': direction,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  /// Okutulan barkoda uyan aktif urunler (sunucuda `barcode=` ile; bosluk/tire
  /// ve bastaki sifir farki yok sayilir).
  Future<List<Map<String, dynamic>>> productsByBarcode(String code) async {
    final resp = await _dio.get('/products', queryParameters: {
      'barcode': productBarcodeOf(code),
      'limit': 20,
      'active': true
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return [
      for (final e in data)
        if (sameBarcode((e as Map)['barcode'], code))
          Map<String, dynamic>.from(e),
    ];
  }

  /// Kategoriler ve ozetleri (urun sayisi, TRY ortalama liste fiyati, en sik
  /// birim/KDV) — pakete kategori bileseni eklerken.
  Future<List<Map<String, dynamic>>> categories() async {
    final resp = await _dio.get('/products/categories');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<FxTable> rates() async {
    try {
      final resp = await _dio.get('/exchange-rates/latest');
      final data = (resp.data['data'] as List?) ?? const [];
      return FxTable({
        for (final e in data)
          (e['currency'] ?? '').toString():
              (e['rate'] as num?)?.toDouble() ?? 0,
      });
    } catch (e) {
      // Kur ikincil veri: paket yine acilir, hata FxTable.error ile gosterilir.
      return FxTable.failed(apiErrorMessage(e));
    }
  }
}

/// API yanitindaki bilesenleri satirlara cevirir: urun bileseni
/// (items[].product) ya da kategori bileseni (items[].category + category_info).
List<BundleLine> bundleLinesOf(Map<String, dynamic> bundle) => [
      for (final it in (bundle['items'] as List? ?? const []))
        if (it is Map && it['product'] is Map)
          BundleLine(Map<String, dynamic>.from(it['product'] as Map),
              parseQty(it['quantity']))
        else if (it is Map && (it['category'] ?? '').toString().isNotEmpty)
          BundleLine(
            categoryProduct('${it['category']}',
                it['category_info'] is Map ? it['category_info'] as Map : null),
            parseQty(it['quantity']),
          ),
    ];

/// Paketteki pasif urunlerin adlari (paket bunlar cikarilana kadar pasif kalir).
List<String> passiveProductsOf(Map<String, dynamic> bundle) => [
      for (final l in bundleLinesOf(bundle))
        if (l.isPassive) l.name,
    ];

double parseQty(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
