import 'dart:math';

/// Rastgele UUID v4: her kullanici mesaji icin bir kez uretilir (`request_id`).
/// Ayni mesaj yeniden gonderilirken degismez; API ikinci kez islemez.
String newRequestId([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40; // surum 4
  b[8] = (b[8] & 0x3f) | 0x80; // RFC 4122 varyanti
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
