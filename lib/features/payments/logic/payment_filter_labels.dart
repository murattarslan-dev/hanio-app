import 'expense_math.dart';
import 'payment_filter.dart';

/// Listede gosterilen ozel filtre etiketleri (KPI ekranindan gelinen
/// kategori / tur / personel / vergi + donem). Bossa liste.
List<String> activeFilterLabels(PaymentFilter f) => [
      if (f.expenseKind != null && f.expenseKind != 'any')
        f.expenseKind == 'none'
            ? 'Cari / diğer'
            : expenseKindLabels[f.expenseKind] ?? f.expenseKind!,
      if ((f.category ?? '').trim().isNotEmpty)
        'Kategori: ${f.category!.trim()}',
      if (f.employeeId != null)
        (f.employeeName ?? '').trim().isEmpty
            ? 'Seçili personel'
            : f.employeeName!.trim(),
      if (f.taxType != null) taxTypeLabels[f.taxType] ?? f.taxType!,
      if (f.period != null) periodText(f.period),
    ];
