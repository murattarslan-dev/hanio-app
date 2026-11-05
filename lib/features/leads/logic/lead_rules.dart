import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Aday asamalari (API `status`), akis sirasiyla.
const leadStatuses = [
  'new',
  'contacted',
  'qualified',
  'proposal',
  'won',
  'lost'
];

/// Asama etiketi; liste, detay ve form ayni etiketleri kullanir. Bilinmeyen
/// deger aynen doner.
String leadStatusLabel(AppLocalizations l, String status) => switch (status) {
      'new' => l.leadsStatusNew,
      'contacted' => l.leadsStatusContacted,
      'qualified' => l.leadsStatusQualified,
      'proposal' => l.leadsStatusProposal,
      'won' => l.leadsStatusWon,
      'lost' => l.leadsStatusLost,
      _ => status,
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
