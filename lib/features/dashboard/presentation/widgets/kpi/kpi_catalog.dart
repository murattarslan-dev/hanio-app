import '../../../logic/kpi_layout.dart';
import 'kpi_cards_finance.dart';
import 'kpi_cards_ops.dart';
import 'kpi_cards_sales.dart';
import 'kpi_def.dart';

/// Tum KPI kartlari (40). Kart id'si API'deki metrik anahtariyla aynidir.
final List<KpiDef> kKpiCatalog = List.unmodifiable([
  ...salesKpis(),
  ...financeKpis(),
  ...opsKpis(),
]);

final Map<String, KpiDef> kKpiById = {for (final d in kKpiCatalog) d.id: d};

/// Duzen dogrulamasi icin: kart id -> desteklenen boyutlar.
final Map<String, List<KpiSize>> kKpiSizes = {
  for (final d in kKpiCatalog) d.id: d.sizes
};
