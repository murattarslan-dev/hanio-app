import 'package:flutter/foundation.dart';

/// Kullanilabilirlik olcumu icin olay kancasi (form terk, tekrar dene, onay
/// sonucu, arama). Varsayilan KAPALI: olaylar hicbir yere gonderilmez; debug
/// derlemede yalniz konsola yazilir.
///
/// Neden kapali: kullanici davranisi olcumu KVKK kapsaminda aydinlatma (ve
/// gerekirse acik riza) ister. Bir hedef (Firebase Analytics, kendi API'miz)
/// secildiginde [UxMetrics.sink] main.dart'ta o hedefe baglanir ve KVKK
/// aydinlatma metnine eklenir.
///
/// Kural: olay ozelliklerine kisisel veri (ad, e-posta, serbest metin, tutar)
/// KONMAZ; yalniz ekran yolu, olay turu, sayilar.
abstract class UxMetricsSink {
  void record(String event, Map<String, Object> props);
}

class _DebugSink implements UxMetricsSink {
  const _DebugSink();

  @override
  void record(String event, Map<String, Object> props) {
    if (kDebugMode) debugPrint('[ux] $event $props');
  }
}

class UxMetrics {
  UxMetrics._();

  /// Olay hedefi. Uretimde baglanana kadar yalniz debug konsolu.
  static UxMetricsSink sink = const _DebugSink();

  static void _track(String event, [Map<String, Object> props = const {}]) {
    try {
      sink.record(event, props);
    } catch (_) {
      // Olcum hatasi kullanici akisini asla bozmaz.
    }
  }

  /// Kirli form onayla terk edildi (ya da kullanici duzenlemeye dondu).
  static void formDiscard({required bool left}) =>
      _track(left ? 'form_abandon' : 'form_discard_cancelled');

  /// Hata ekraninda "Tekrar dene" kullanildi.
  static void errorRetry() => _track('error_retry');

  /// Onay diyalogu sonucu (yikici mi, onaylandi mi).
  static void confirm({required bool destructive, required bool confirmed}) =>
      _track('confirm_action',
          {'destructive': destructive, 'confirmed': confirmed});

  /// Global arama: sorgu uzunlugu ve sonuc sayisi (sorgunun kendisi degil).
  static void search({required int queryLength, required int results}) =>
      _track('global_search', {'q_len': queryLength, 'results': results});

  /// "Sonuc yok" ekranindan filtreler temizlendi.
  static void clearFilters() => _track('no_results_clear');
}
