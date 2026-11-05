import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Musteri haklari (teslim edilmemis urun/kategori kalemleri), haktan teslimat,
/// teslimat gecmisi ve seri/lot (UTS) sorgulari.
class EntitlementRepository {
  final Dio _dio = sl<DioClient>().dio;

  List<Map<String, dynamic>> _list(Response resp) =>
      ((resp.data['data'] as List?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  /// Musterinin haklari: [{key, kind, category?, product?, name, unit, total,
  /// delivered, remaining, lines:[...], delivered_products:[...]}].
  /// [includeCompleted]: tamamen teslim edilmis haklar da gelsin.
  Future<List<Map<String, dynamic>>> list(String customerId,
      {bool includeCompleted = false}) async {
    final resp = await _dio.get('/entitlements', queryParameters: {
      'customer_id': customerId,
      if (includeCompleted) 'include_completed': 'true',
    });
    return _list(resp);
  }

  /// Haktan teslimat. Body: {customer_id, key, product_id?, warehouse_id,
  /// quantity, serials?, contact_id?, delivered_at?, note?}. Donus: guncel haklar.
  Future<List<Map<String, dynamic>>> deliver(Map<String, dynamic> body) async =>
      _list(await _dio.post('/entitlements/deliver', data: body));

  /// Teslimat gecmisi (en yeni once), seri/lot numaralariyla.
  Future<({List<Map<String, dynamic>> items, int total})> deliveries({
    String? customerId,
    String? productId,
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/deliveries', queryParameters: {
      'page': page,
      'limit': limit,
      if (customerId != null) 'customer_id': customerId,
      if (productId != null) 'product_id': productId,
    });
    final items = _list(resp);
    return (
      items: items,
      total: (resp.data['meta']?['total'] as num?)?.toInt() ?? items.length
    );
  }

  /// Seri/lot sorgusu: [q] seri ya da lot no icinde arar. [utsStatus]:
  /// pending | notified | not_required.
  Future<({List<Map<String, dynamic>> items, int total})> serials({
    String? q,
    String? customerId,
    String? utsStatus,
    int page = 1,
    int limit = 30,
  }) async {
    final resp = await _dio.get('/serials', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (customerId != null) 'customer_id': customerId,
      if (utsStatus != null) 'uts_status': utsStatus,
    });
    final items = _list(resp);
    return (
      items: items,
      total: (resp.data['meta']?['total'] as num?)?.toInt() ?? items.length
    );
  }

  Future<void> setUts(List<String> ids, String status) async =>
      _dio.patch('/serials/uts', data: {'ids': ids, 'status': status});

  /// Kategorideki aktif urunler (kategori hakkindan urun secmek icin).
  Future<List<Map<String, dynamic>>> categoryProducts(String category) async {
    final resp = await _dio.get('/products',
        queryParameters: {'category': category, 'limit': 200});
    return [
      for (final p in _list(resp))
        if (p['is_active'] != false) p,
    ];
  }

  Future<Map<String, dynamic>> product(String id) async {
    final resp = await _dio.get('/products/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Depolar: id -> ad.
  Future<Map<String, String>> warehouses() async {
    final resp = await _dio
        .get('/warehouses', queryParameters: {'limit': 200, 'active': 'true'});
    return {
      for (final w in _list(resp)) '${w['id']}': (w['name'] ?? '').toString()
    };
  }

  /// Musterinin yetkili kisileri (teslim alan hekim secimi).
  Future<List<Map<String, dynamic>>> contacts(String customerId) async {
    final resp = await _dio.get('/contacts',
        queryParameters: {'customer_id': customerId, 'limit': 200});
    return _list(resp);
  }
}

/// 2026-10-13T.. -> 13.10.2026 (gecersizse bos). Ortak `dayText`: takvim
/// gunu (SKT, gece yarisi UTC) kaydirilmaz, saatli damga yerel gune cevrilir.
String trDate(dynamic v) => dayText(v);

/// Takip turu etiketi.
String trackingLabel(String? t) => switch (t) {
      'serial' => l10nCurrent.entitlementsTrackingSerial,
      'lot' => l10nCurrent.entitlementsTrackingLot,
      _ => l10nCurrent.entitlementsTrackingNone,
    };

/// UTS durum etiketi.
String utsLabel(String? s) => switch (s) {
      'notified' => l10nCurrent.entitlementsUtsNotified,
      'not_required' => l10nCurrent.entitlementsUtsNotRequired,
      _ => l10nCurrent.entitlementsUtsPending,
    };
