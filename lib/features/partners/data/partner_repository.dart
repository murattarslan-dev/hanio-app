import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../crud/model/field_def.dart';
import '../../crud/model/module_config.dart';
import 'partner_insights.dart';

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
  /// [role]: `customer` | `supplier` | `debtor` | null.
  /// `debtor` = vadesi gecmis odemesi olan partner. API'de boyle bir filtre
  /// YOK; id kumesi [overduePartnerIds] ile cikarilip yerelde suzuluyor.
  /// Kume hazirsa [overdueIds] ile gecirilerek tekrar istek atilmasi onlenir.
  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    String? role,
    int page = 1,
    int limit = 20,
    Set<String>? overdueIds,
  }) async {
    if (role == 'debtor') {
      return _debtorsPaged(
          q: q, page: page, limit: limit, overdueIds: overdueIds);
    }
    final resp = await _dio.get('/customers', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (role != null && role.isNotEmpty) 'role': role,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<({List<Map<String, dynamic>> items, int total})> _debtorsPaged({
    String? q,
    int page = 1,
    int limit = 20,
    Set<String>? overdueIds,
  }) async {
    final ids = overdueIds ?? await overduePartnerIds();
    if (ids.isEmpty) return (items: <Map<String, dynamic>>[], total: 0);
    final all = await listPaged(q: q, limit: _maxLimit);
    final hit = all.items
        .where((m) => ids.contains((m['id'] ?? '').toString()))
        .toList();
    final from = ((page - 1) * limit).clamp(0, hit.length);
    final to = (from + limit).clamp(0, hit.length);
    return (items: hit.sublist(from, to), total: hit.length);
  }

  /// Filtre ciplerinin sayaclari. Tumu/Musteri/Tedarikci gercek toplamlardir
  /// (limit=1 ile yalnizca meta.total okunur); "Borclu" [overdueIds] kumesiyle
  /// eslesen partner sayisidir.
  /// TODO(api): GET /customers/stats gelince tek istege dusecek.
  Future<PartnerFilterCounts> filterCounts(
      {String? q, Set<String>? overdueIds}) async {
    Future<int> totalOf(String? role) async {
      final r =
          await listPaged(q: q, role: role, limit: 1, overdueIds: overdueIds);
      return r.total;
    }

    final results = await Future.wait([
      totalOf(null),
      totalOf('customer'),
      totalOf('supplier'),
      totalOf('debtor'),
    ]);
    return PartnerFilterCounts(
      all: results[0],
      customer: results[1],
      supplier: results[2],
      debtor: results[3],
    );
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
  ///
  /// Dort istek atar:
  ///   GET /orders?customer_id=..&limit=100    (created_at DESC)
  ///   GET /payments?customer_id=..&limit=100  (received_at DESC)
  ///   GET /customers/:id/top-products         (en cok alinan urunler — teslim edilen miktara gore)
  ///   GET /customers/:id/stats                (ort. tahsilat suresi)
  Future<PartnerInsights> insights(String id) async {
    final results = await Future.wait([
      _orders(id),
      _paymentsIn(id),
      _topProducts(id),
      _avgCollectionDays(id),
    ]);
    final orders =
        results[0] as ({List<Map<String, dynamic>> items, int total});
    final payments = results[1] as List<Map<String, dynamic>>;
    final topProducts = results[2] as List<PartnerTopProduct>;
    final avgCollectionDays = results[3] as int?;

    final now = DateTime.now();
    final since12m = DateTime(now.year - 1, now.month, now.day);

    // --- siparisler
    var revenue12m = 0.0;
    var hasOverdue = false;
    for (final o in orders.items) {
      final d = DateTime.tryParse((o['order_date'] ?? '').toString());
      if (d != null && d.isAfter(since12m)) {
        revenue12m += _try(o['grand_total'], o['fx_rate_to_try']);
      }
      final remaining = (o['remaining_amount'] as num?)?.toDouble() ?? 0;
      final due = DateTime.tryParse((o['due_date'] ?? '').toString());
      if (_isDebt(o) &&
          remaining > 0 &&
          due != null &&
          due.isBefore(DateTime(now.year, now.month, now.day))) {
        hasOverdue = true;
      }
    }
    final recentOrders = [
      for (final o in orders.items.take(3)) _toRecentOrder(o),
    ];

    // --- odemeler: son 7 ay + son 3 hareket
    const monthNames = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara'
    ];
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
        label: monthNames[m.month - 1],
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
      payments: PartnerPayments(
          total: total,
          deltaPercent: delta,
          months: months,
          recent: recentPayments),
      topProducts: topProducts,
      recentOrders: recentOrders,
      hasOverdue: hasOverdue,
    );
  }

  /// Vadesi gecmis, odenmemis siparisi olan partnerlerin id kumesi.
  /// Liste ekranindaki "Borçlu" rozeti bunu kullanir.
  ///
  /// Toplu bir "gecikmis" filtresi olmadigi icin odemesi tamamlanmamis
  /// siparisler (payment_status = unpaid | partial) taranir.
  /// TODO(api): GET /orders?due_before=... ya da GET /customers?overdue=true
  /// eklenince tek istege duser ve [_insightScan] tavani kalkar.
  Future<Set<String>> overduePartnerIds() async {
    final today = DateTime.now();
    final midnight = DateTime(today.year, today.month, today.day);
    final batches = await Future.wait([
      _ordersByPaymentStatus('unpaid'),
      _ordersByPaymentStatus('partial'),
    ]);
    final out = <String>{};
    for (final batch in batches) {
      for (final o in batch) {
        final remaining = (o['remaining_amount'] as num?)?.toDouble() ?? 0;
        final due = DateTime.tryParse((o['due_date'] ?? '').toString());
        if (_isDebt(o) &&
            remaining > 0 &&
            due != null &&
            due.isBefore(midnight)) {
          out.add((o['customer_id'] ?? '').toString());
        }
      }
    }
    out.remove('');
    return out;
  }

  /// Taslak teklif ve iptal edilmis siparis borc degildir (gecikme sayilmaz).
  static bool _isDebt(Map<String, dynamic> o) {
    final st = (o['status'] ?? '').toString();
    return st != 'draft' && st != 'cancelled';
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

  Future<List<Map<String, dynamic>>> _ordersByPaymentStatus(
      String status) async {
    final resp = await _dio.get('/orders', queryParameters: {
      'payment_status': status,
      'page': 1,
      'limit': _insightScan,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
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
  /// Ikincil bir kart oldugu icin hata detay ekranini dusurmez; bos liste doner.
  Future<List<PartnerTopProduct>> _topProducts(String customerId) async {
    try {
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
    } catch (_) {
      return const [];
    }
  }

  /// Ortalama tahsilat suresi (gun). Dagitilmis tahsilat yoksa ya da istek
  /// basarisizsa null — kart "—" gosterir.
  Future<int?> _avgCollectionDays(String customerId) async {
    try {
      final resp = await _dio.get('/customers/$customerId/stats');
      return (resp.data['data']?['avg_collection_days'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  /// Tutari TRY'ye normalize eder (kasa/cari her zaman TRY tutuluyor).
  static double _try(dynamic amount, dynamic fxRate) {
    final a = (amount as num?)?.toDouble() ?? 0;
    final r = (fxRate as num?)?.toDouble() ?? 1;
    return a * (r <= 0 ? 1 : r);
  }

  static const _orderStatusLabels = {
    'draft': 'Taslak',
    'confirmed': 'Onaylandı',
    'delivered': 'Teslim',
    'cancelled': 'İptal',
  };

  static PartnerRecentOrder _toRecentOrder(Map<String, dynamic> o) {
    final status = (o['status'] ?? '').toString();
    final date = DateTime.tryParse((o['order_date'] ?? '').toString());
    final code = (o['code'] ?? '').toString();
    return PartnerRecentOrder(
      id: (o['id'] ?? '').toString(),
      title: code.isEmpty ? 'Sipariş' : code,
      subtitle: date == null ? '' : _dayLabel(date),
      amount: _try(o['grand_total'], o['fx_rate_to_try']),
      status: _orderStatusLabels[status] ?? status,
      tone: switch (status) {
        'confirmed' || 'delivered' => OrderTone.teal,
        'cancelled' => OrderTone.danger,
        _ => OrderTone.neutral,
      },
    );
  }

  static String _dayLabel(DateTime d) {
    const m = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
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
