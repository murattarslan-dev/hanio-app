import '../../../core/utils/format.dart';

/// Bir para birimindeki kasalarin toplami (vadesiz / vadeli ayrimiyla).
class CurrencyTotal {
  const CurrencyTotal(
      {required this.currency,
      required this.total,
      required this.liquid,
      required this.term,
      required this.count});

  final String currency;
  final double total;

  /// Vadesiz (harcanabilir) ve vadeli (POS, vadeli mevduat) kisimlar.
  final double liquid;
  final double term;

  /// Bu para birimindeki kasa sayisi.
  final int count;
}

/// Kasalari para birimine gore toplar: farkli birimler birbirine eklenmez
/// (kur cevrimi yok). Sira: TRY once, sonra alfabetik. Birimi bos kasa TRY sayilir.
List<CurrencyTotal> cashTotalsByCurrency(List<Map<String, dynamic>> accounts) {
  final sums = <String, ({double liquid, double term, int count})>{};
  for (final a in accounts) {
    final raw = (a['currency'] ?? '').toString().trim().toUpperCase();
    final cur = raw.isEmpty ? 'TRY' : raw;
    final bal = parseNum(a['balance']) ?? 0;
    final liquid = a['is_liquid'] == true;
    final s = sums[cur] ?? (liquid: 0.0, term: 0.0, count: 0);
    sums[cur] = (
      liquid: s.liquid + (liquid ? bal : 0),
      term: s.term + (liquid ? 0 : bal),
      count: s.count + 1,
    );
  }
  final keys = sums.keys.toList()
    ..sort((a, b) {
      if (a == b) return 0;
      if (a == 'TRY') return -1;
      if (b == 'TRY') return 1;
      return a.compareTo(b);
    });
  return [
    for (final k in keys)
      CurrencyTotal(
        currency: k,
        liquid: sums[k]!.liquid,
        term: sums[k]!.term,
        total: sums[k]!.liquid + sums[k]!.term,
        count: sums[k]!.count,
      ),
  ];
}
