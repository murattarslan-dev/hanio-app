import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';
import '../logic/partner_revenue.dart';
import 'partner_insights.dart';
import 'partner_overdue.dart';

class PartnerRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// API tarafinda limit ust siniri (bkz. hanio-api customer.list).
  static const _maxLimit = 100;

  // ---- partner (customers) ----
  Future<List<Map<String, dynamic>>> list({String? q}) async {
    final r = await listPaged(q: q, limit: _maxLimit);
    return r.items;
  }

  /// Sayfali liste: items + toplam kayit (pager icin).
  ///
  /// [role]: `customer` | `supplier` | null.
  /// [overdue]: yalniz vadesi gecmis, odenmemis satis taksiti olan partnerler
  /// (`GET /customers?overdue=true`, "Borçlu" hizli filtresi). Her kayit
  /// gecikmis toplamini `overdue_amount` (TRY) ile tasir; rozet bunu okur.
  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    String? role,
    bool overdue = false,
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (role != null && role.isNotEmpty) 'role': role,
      if (overdue) 'overdue': 'true',
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  /// Filtre ciplerinin sayaclari tek istekle (`GET /customers/stats`; liste
  /// ile ayni `q` filtresi, sayaclar API'de hesaplanir).
  ///
  /// Uc nokta olmayan eski API'de (`/customers/:id`'ye duser: 400/404) her
  /// filtre icin limit=1 ile meta.total okunur (4 hafif istek).
  Future<PartnerFilterCounts> filterCounts({String? q}) async {
    try {
      final resp = await _dio.get('/customers/stats', queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
      });
      return PartnerFilterCounts.fromJson(
          Map<String, dynamic>.from(resp.data['data'] as Map));
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code != 400 && code != 404) rethrow;
    }

    Future<int> totalOf({String? role, bool overdue = false}) async {
      final r = await listPaged(q: q, role: role, overdue: overdue, limit: 1);
      return r.total;
    }

    final results = await Future.wait([
      totalOf(),
      totalOf(role: 'customer'),
      totalOf(role: 'supplier'),
      totalOf(overdue: true),
    ]);
    return PartnerFilterCounts(
      all: results[0],
      customer: results[1],
      supplier: results[2],
      debtor: results[3],
    );
  }

  /// Partnerin vadesi gecmis, odenmemis satis taksitleri
  /// (GET /customers/:id/overdue; tanim API'de).
  Future<PartnerOverdue> overdue(String id) async {
    final resp = await _dio.get('/customers/$id/overdue');
    return PartnerOverdue.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  /// Sirket kaydi (ad, iletisim) — hatirlatma imzasi icin.
  Future<Map<String, dynamic>> company() async {
    final resp = await _dio.get('/companies');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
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

  Future<void> create(Map<String, dynamic> body) async =>
      _dio.post('/customers', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/customers/$id', data: body);

  Future<String> uploadImage(XFile file) async {
    final MultipartFile mf = kIsWeb
        ? MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name)
        : await MultipartFile.fromFile(file.path, filename: file.name);
    final form = FormData.fromMap({'file': mf, 'folder': 'partners'});
    final resp = await _dio.post('/uploads', data: form);
    return resp.data['data']['url'] as String;
  }

  // ---- detay kartlari ----

  /// Kac siparis/odeme kaydi taranir (API limit tavani).
  static const _insightScan = _maxLimit;

  /// Detaydaki ciro / odeme / urun / siparis kartlarinin verisi.
  /// (Vadesi gecen odemeler ayri: [overdue].)
  ///
  /// Dort istek atar:
  ///   GET /orders?customer_id=..&limit=100    (created_at DESC)
  ///   GET /payments?customer_id=..&limit=100  (received_at DESC)
  ///   GET /customers/:id/top-products         (en cok alinan urunler — teslim edilen miktara gore)
  ///   GET /customers/:id/stats                (ort. tahsilat suresi)
  Future<PartnerInsights> insights(String id) async {
    // Yan kartlarin hatasi sayfayi dusurmez, ilgili kartta gosterilir.
    String? topError;
    String? statsError;
    final results = await Future.wait([
      _orders(id),
      _paymentsIn(id),
      _topProducts(id).catchError((Object e) {
        topError = apiErrorMessage(e);
        return const <PartnerTopProduct>[];
      }),
      _avgCollectionDays(id).catchError((Object e) {
        statsError = apiErrorMessage(e);
        return null;
      }),
    ]);
    final orders =
        results[0] as ({List<Map<String, dynamic>> items, int total});
    final payments = results[1] as List<Map<String, dynamic>>;
    final topProducts = results[2] as List<PartnerTopProduct>;
    final avgCollectionDays = results[3] as int?;

    final now = DateTime.now();
    final since12m = DateTime(now.year - 1, now.month, now.day);

    // --- siparisler (vade gecikmesi burada hesaplanmaz: GET /customers/:id/overdue)
    // 12 ay ciro: yalniz gecerli satislar (taslak/iptal/alis haric) — partner_revenue.dart.
    final revenue12m = revenueSince(orders.items, since12m,
        (o) => _try(o['grand_total'], o['fx_rate_to_try']));
    final recentOrders = [
      for (final o in orders.items.take(3)) _toRecentOrder(o),
    ];

    // --- odemeler: son 7 ay + son 3 hareket
    final buckets = <String, double>{};
    for (final p in payments) {
      final d = DateTime.tryParse((p['received_at'] ?? '').toString());
      if (d == null) continue;
      final key = '${d.year}-${d.month}';
      buckets[key] =
          (buckets[key] ?? 0) + _try(p['amount'], p['fx_rate_to_try']);
    }
    final months = <PartnerMonthBar>[];
    for (var i = 6; i >= 0; i--) {
      final m = DateTime(now.year, now.month - i, 1);
      months.add(PartnerMonthBar(
        label: l10nCurrent.calendarMonthShort('${m.month}'),
        value: buckets['${m.year}-${m.month}'] ?? 0,
        tone: i == 0 ? BarTone.strong : (i <= 2 ? BarTone.mid : BarTone.soft),
      ));
    }
    final total = months.fold<double>(0, (a, b) => a + b.value);
    // Degisim: bu ay vs onceki ay.
    final prev = months[months.length - 2].value;
    final last = months.last.value;
    final delta =
        prev <= 0 ? (last > 0 ? 100.0 : 0.0) : (last - prev) / prev * 100;

    final recentPayments = <PartnerPaymentEntry>[
      for (final p in payments.take(3))
        PartnerPaymentEntry(
          date: DateTime.tryParse((p['received_at'] ?? '').toString()) ?? now,
          amount: _try(p['amount'], p['fx_rate_to_try']),
        ),
    ];

    return PartnerInsights(
      revenue12m: revenue12m,
      orderCount: orders.total,
      avgCollectionDays: avgCollectionDays,
      avgCollectionError: statsError,
      payments: PartnerPayments(
          total: total,
          deltaPercent: delta,
          months: months,
          recent: recentPayments),
      topProducts: topProducts,
      topProductsError: topError,
      recentOrders: recentOrders,
    );
  }

  Future<({List<Map<String, dynamic>> items, int total})> _orders(
      String customerId) async {
    final resp = await _dio.get('/orders', queryParameters: {
      'customer_id': customerId,
      'page': 1,
      'limit': _insightScan,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  /// Partnerin BIZE yaptigi odemeler (direction = in).
  Future<List<Map<String, dynamic>>> _paymentsIn(String customerId) async {
    final resp = await _dio.get('/payments', queryParameters: {
      'customer_id': customerId,
      'page': 1,
      'limit': _insightScan,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((e) => (e['direction'] ?? 'in') == 'in')
        .toList();
  }

  /// Partnerin en cok aldigi urunler (iptal disi satis kalemleri, miktar DESC).
  /// Hata [insights] icinde yakalanir ve kartta gosterilir.
  Future<List<PartnerTopProduct>> _topProducts(String customerId) async {
    final resp = await _dio.get('/customers/$customerId/top-products',
        queryParameters: {'limit': 4});
    final data = (resp.data['data'] as List?) ?? const [];
    return [
      for (final e in data)
        PartnerTopProduct(
          name: ((e as Map)['name'] ?? '').toString(),
          quantity: (e['quantity'] as num?)?.toDouble() ?? 0,
        ),
    ];
  }

  /// Ortalama tahsilat suresi (gun). Dagitilmis tahsilat yoksa null — kart
  /// "—" gosterir. Hata [insights] icinde yakalanir.
  Future<int?> _avgCollectionDays(String customerId) async {
    final resp = await _dio.get('/customers/$customerId/stats');
    return (resp.data['data']?['avg_collection_days'] as num?)?.toInt();
  }

  /// Tutari TRY'ye normalize eder (kasa/cari her zaman TRY tutuluyor).
  static double _try(dynamic amount, dynamic fxRate) {
    final a = (amount as num?)?.toDouble() ?? 0;
    final r = (fxRate as num?)?.toDouble() ?? 1;
    return a * (r <= 0 ? 1 : r);
  }

  static String _orderStatusLabel(String status) {
    final l = l10nCurrent;
    return switch (status) {
      'draft' => l.partnersOrderStatusDraft,
      'confirmed' => l.partnersOrderStatusConfirmed,
      'delivered' => l.partnersOrderStatusDelivered,
      'cancelled' => l.partnersOrderStatusCancelled,
      _ => status,
    };
  }

  static PartnerRecentOrder _toRecentOrder(Map<String, dynamic> o) {
    final status = (o['status'] ?? '').toString();
    final date = DateTime.tryParse((o['order_date'] ?? '').toString());
    final code = (o['code'] ?? '').toString();
    return PartnerRecentOrder(
      id: (o['id'] ?? '').toString(),
      title: code.isEmpty ? l10nCurrent.partnersOrderFallback : code,
      subtitle: date == null ? '' : dayText(date),
      amount: _try(o['grand_total'], o['fx_rate_to_try']),
      status: _orderStatusLabel(status),
      tone: switch (status) {
        'confirmed' || 'delivered' => OrderTone.teal,
        'cancelled' => OrderTone.danger,
        _ => OrderTone.neutral,
      },
    );
  }

  // ---- contacts ----
  Future<List<Map<String, dynamic>>> contacts(String customerId) async {
    final resp = await _dio
        .get('/contacts', queryParameters: {'customer_id': customerId});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> createContact(Map<String, dynamic> body) async =>
      _dio.post('/contacts', data: body);
  Future<void> updateContact(String id, Map<String, dynamic> body) async =>
      _dio.patch('/contacts/$id', data: body);
  Future<void> deleteContact(String id) async => _dio.delete('/contacts/$id');
}
