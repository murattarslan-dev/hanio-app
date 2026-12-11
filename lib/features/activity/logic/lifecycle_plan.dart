import 'package:dio/dio.dart';

/// Eylem anahtarlari (API `/activity/:module/:id/<action>`).
class LifeAction {
  LifeAction._();
  static const cancel = 'cancel';
  static const reactivate = 'reactivate';
  static const delete = 'delete';
}

/// Plandaki tek satir (etki, engel ya da not). Metni API uretir.
class LifeLine {
  const LifeLine({required this.code, required this.message, this.refCode});
  final String code;
  final String message;

  /// Bagli kaydin kodu (THS-0003, IAD-0001 ...), varsa.
  final String? refCode;

  factory LifeLine.fromJson(Map<String, dynamic> j) {
    final ref = j['ref'] is Map ? Map<String, dynamic>.from(j['ref']) : null;
    final code = '${ref?['code'] ?? ''}';
    return LifeLine(
      code: '${j['code'] ?? j['kind'] ?? ''}',
      message: '${j['message'] ?? ''}',
      refCode: code.isEmpty ? null : code,
    );
  }
}

/// Bagli kayit (yeniden aktif etmede istege bagli zincir).
class LifeRef {
  const LifeRef({required this.module, required this.id, this.code});
  final String module;
  final String id;
  final String? code;

  String get label => (code ?? '').isNotEmpty ? code! : id;

  factory LifeRef.fromJson(Map<String, dynamic> j) => LifeRef(
        module: '${j['module'] ?? ''}',
        id: '${j['id'] ?? ''}',
        code: (j['code'] ?? '').toString().isEmpty ? null : '${j['code']}',
      );
}

List<T> _parse<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
    ((v as List?) ?? const [])
        .whereType<Map>()
        .map((e) => f(Map<String, dynamic>.from(e)))
        .toList();

/// Eylem onizlemesi: etkiler (zincir dahil), engeller, notlar.
class LifePlan {
  const LifePlan({
    required this.action,
    this.allowed = true,
    this.effects = const [],
    this.blockers = const [],
    this.notes = const [],
    this.optional = const [],
  });

  final String action;
  final bool allowed;
  final List<LifeLine> effects;
  final List<LifeLine> blockers;
  final List<LifeLine> notes;
  final List<LifeRef> optional;

  /// Zincirle birlikte iptal/silinecek ya da serbest kalacak bagli kayitlar.
  List<LifeLine> get chain => effects.where((e) => e.refCode != null).toList();

  /// Bagli kayit disindaki etkiler (stok, cari, kasa, hak ...).
  List<LifeLine> get sideEffects =>
      effects.where((e) => e.refCode == null).toList();

  factory LifePlan.fromJson(Map<String, dynamic> j) => LifePlan(
        action: '${j['action'] ?? ''}',
        allowed: j['allowed'] != false &&
            ((j['blockers'] as List?) ?? const []).isEmpty,
        effects: _parse(j['effects'], LifeLine.fromJson),
        blockers: _parse(j['blockers'], LifeLine.fromJson),
        notes: _parse(j['notes'], LifeLine.fromJson),
        optional: _parse(j['optional'], LifeRef.fromJson),
      );
}

/// Eylem engellendi (API 400 action_blocked); gerekceler listelenir.
class LifeBlockedException implements Exception {
  const LifeBlockedException(this.reasons, {this.message = ''});
  final List<LifeLine> reasons;
  final String message;

  static LifeBlockedException? fromDio(DioException e) {
    final d = e.response?.data;
    if (d is! Map || d['error'] is! Map) return null;
    final err = Map<String, dynamic>.from(d['error'] as Map);
    if (err['code'] != 'action_blocked') return null;
    final details =
        err['details'] is Map ? Map<String, dynamic>.from(err['details']) : {};
    final reasons = _parse(details['blockers'], LifeLine.fromJson);
    return LifeBlockedException(
        reasons.isEmpty
            ? [LifeLine(code: 'blocked', message: '${err['message'] ?? ''}')]
            : reasons,
        message: '${err['message'] ?? ''}');
  }

  @override
  String toString() => message;
}
