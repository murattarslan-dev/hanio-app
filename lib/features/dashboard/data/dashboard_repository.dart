import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../logic/kpi_layout.dart';

class DashboardRepository {
  Dio get _dio => sl<DioClient>().dio;

  static const _layoutCacheKey = 'dashboard_kpi_layout_v1';

  /// Istenen KPI metrikleri (anahtar -> veri). Donem: today | month | year.
  Future<Map<String, dynamic>> metrics(List<String> keys,
      {required String period}) async {
    if (keys.isEmpty) return const {};
    final resp = await _dio.get('/dashboard/metrics',
        queryParameters: {'keys': keys.join(','), 'period': period});
    final data = resp.data['data'] as Map;
    return Map<String, dynamic>.from((data['metrics'] as Map?) ?? const {});
  }

  /// Kullanicinin kayitli duzeni (ham). Hic kaydetmemisse null.
  Future<List?> layout() async {
    final resp = await _dio.get('/dashboard/layout');
    final items = (resp.data['data'] as Map?)?['items'];
    return items is List ? items : null;
  }

  Future<void> saveLayout(List<KpiSlot> slots) async {
    await _dio.put('/dashboard/layout', data: {
      'items': [for (final s in slots) s.toJson()]
    });
  }

  /// Son bilinen duzen (hizli ilk cizim icin cihazda).
  Future<List?> cachedLayout() async {
    try {
      final raw =
          (await SharedPreferences.getInstance()).getString(_layoutCacheKey);
      final v = raw == null ? null : jsonDecode(raw);
      return v is List ? v : null;
    } catch (_) {
      // Onbellek istege bagli: okunamazsa sunucudaki duzen beklenir.
      return null;
    }
  }

  Future<void> cacheLayout(List<KpiSlot> slots) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
          _layoutCacheKey, jsonEncode([for (final s in slots) s.toJson()]));
    } catch (_) {
      // Onbellek yazilamazsa yalniz ilk cizim hizlanmaz; kaynak sunucu.
    }
  }

  /// Header'daki doviz kurlari.
  Future<List> rates() async {
    final resp = await _dio.get('/exchange-rates/latest');
    return (resp.data['data'] as List?) ?? const [];
  }
}
