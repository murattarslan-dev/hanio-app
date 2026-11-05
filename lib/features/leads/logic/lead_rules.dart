import '../../../core/utils/format.dart';

/// Aday asamalari (API `status`) -> Turkce etiket. Liste, detay ve form ayni
/// etiketleri kullanir.
const leadStatusLabels = {
  'new': 'Yeni',
  'contacted': 'Görüşüldü',
  'qualified': 'Nitelikli',
  'proposal': 'Teklif',
  'won': 'Kazanıldı',
  'lost': 'Kaybedildi',
};

/// Asama rozet tonu: olumlu (won/qualified), teklif, olumsuz (lost), notr.
enum LeadTone { positive, proposal, negative, neutral }

LeadTone leadStatusTone(String status) => switch (status) {
      'won' || 'qualified' => LeadTone.positive,
      'proposal' => LeadTone.proposal,
      'lost' => LeadTone.negative,
      _ => LeadTone.neutral,
    };

/// Tahmini deger metni: deger yoksa ya da 0 ise null (listede "0,00" yerine
/// hic gosterilmez). Para birimi yoksa TRY.
String? leadValueText(Map<String, dynamic> lead) {
  final v = parseNum(lead['estimated_value']);
  if (v == null || v == 0) return null;
  final cur = (lead['currency'] ?? '').toString().trim();
  return money(v, currency: cur.isEmpty ? 'TRY' : cur);
}
