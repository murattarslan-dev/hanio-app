import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import 'calendar_event.dart';

/// Takvim verisi: aralik icindeki olaylar + gecikenler ozeti.
class CalendarData {
  const CalendarData({
    this.events = const [],
    this.overdueReceivable = 0,
    this.overduePayable = 0,
    this.overdueInstallments = 0,
    this.overdueTasks = 0,
    this.withdrawable = 0,
  });

  final List<CalendarEvent> events;

  /// Vadesi gecmis ve odenmemis taksitler (TRY) ve sayilari.
  final double overdueReceivable;
  final double overduePayable;
  final int overdueInstallments;
  final int overdueTasks;

  /// Vadeli hesaplarda (POS) vadesi dolup henuz cekilmemis toplam.
  final double withdrawable;

  factory CalendarData.fromJson(Map<String, dynamic> j) {
    final od = (j['overdue'] as Map?) ?? const {};
    double d(Object? v) => (v as num?)?.toDouble() ?? 0;
    return CalendarData(
      events: [
        for (final e in (j['events'] as List?) ?? const [])
          if (CalendarEvent.fromJson(Map<String, dynamic>.from(e as Map))
              case final ev?)
            ev,
      ],
      overdueReceivable: d(od['receivable']),
      overduePayable: d(od['payable']),
      overdueInstallments: (od['installments'] as num?)?.toInt() ?? 0,
      overdueTasks: (od['tasks'] as num?)?.toInt() ?? 0,
      withdrawable: d(j['withdrawable']),
    );
  }
}

class CalendarRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// [from]..[to] (dahil) arasindaki olaylar. API en fazla 62 gun kabul eder.
  Future<CalendarData> range(DateTime from, DateTime to) async {
    final resp = await _dio
        .get('/calendar', queryParameters: {'from': ymd(from), 'to': ymd(to)});
    return CalendarData.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }
}
